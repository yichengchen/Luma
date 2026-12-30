import AVFoundation
import MediaPlayer
import MelismaFormats
import MelismaModel
import UIKit

struct Line {
  let seconds: Double
  let text: String
  static func parse(_ raw: String) -> [Self] {
    var lines = [Line]()
    let pattern = try! NSRegularExpression(pattern: #"\[(\d+):(\d{1,2}(?:\.\d{1,3})?)\]"#)
    for row in raw.components(separatedBy: .newlines) {
      let str = row as NSString
      let times = pattern.matches(in: row, range: NSRange(location: 0, length: str.length))
      guard let end = times.last else { continue }
      let text = str.substring(from: NSMaxRange(end.range)).trimmingCharacters(in: .whitespaces)
      if text.isEmpty { continue }
      for time in times {
        let m = Double(str.substring(with: time.range(at: 1))) ?? 0
        let s = Double(str.substring(with: time.range(at: 2))) ?? 0
        lines.append(Self(seconds: m * 60 + s, text: text))
      }
    }
    return lines.sorted { $0.seconds < $1.seconds }
  }
}

@MainActor final class Player {
  static let main = Player()
  var music: Music!
  private let av = AVPlayer()
  private(set) var queue = [Media]()
  private(set) var index = 0
  private var revision = UUID()
  private var loading: Task<Void, Never>?
  private var observation: NSKeyValueObservation?
  private var notifications = [NSObjectProtocol]()
  private var periodic: Any?
  private var reported = false
  private var nowArtwork: MPMediaItemArtwork?
  var current: Media? { queue.indices.contains(index) ? queue[index] : nil }
  var playing: Bool { av.rate != 0 }
  var elapsed: Double {
    let t = av.currentTime().seconds
    return t.isFinite ? max(0, t) : 0
  }
  var duration: Double {
    if let d = av.currentItem?.duration.seconds, d.isFinite && d > 0 { return d }
    return current?.raw["duration"] as? Double ?? 0
  }
  private(set) var quality: StreamQuality?
  var status = ""
  var cover: UIImage?
  private(set) var document: LyricsDocument?
  private(set) var lyricID = UUID()
  private(set) var lyricsLoading = false
  private var lyricTask: Task<Void, Never>?
  private var playbackObservation: NSKeyValueObservation?
  var clockRunning: Bool { av.timeControlStatus == .playing }
  var lines = [Line]()
  var plain = ""
  var like = false
  var mode = 0
  var modeName: String { ["顺序播放", "随机播放", "单曲循环", "列表循环"][mode] }
  var changed: (() -> Void)?
  private var history = [Int]()
  private var lastRemoteToggle: Double = 0
  private init() {
    let audio = AVAudioSession.sharedInstance()
    try? audio.setCategory(.playback, mode: .default)
    let remote = MPRemoteCommandCenter.shared()
    for (command, action) in [
      (remote.playCommand, 0), (remote.pauseCommand, 1), (remote.togglePlayPauseCommand, 2),
      (remote.previousTrackCommand, 3), (remote.nextTrackCommand, 4),
    ] {
      command.isEnabled = true
      command.addTarget { [weak self] _ in
        Task { @MainActor in
          guard let self, self.current != nil else { return }
          switch action {
          case 0: if !self.playing { self.toggleRemote() }
          case 1: self.av.pause()
          case 2: self.toggleRemote()
          case 3: self.skip(-1)
          default: self.skip(1)
          }
          self.publish()
        }
        return .success
      }
    }
    playbackObservation = av.observe(\.timeControlStatus, options: [.new]) { [weak self] _, _ in
      Task { @MainActor in self?.changed?() }
    }
    periodic = av.addPeriodicTimeObserver(
      forInterval: CMTime(seconds: 1, preferredTimescale: 600), queue: .main
    ) { [weak self] _ in
      Task { @MainActor in
        guard let self else { return }
        if self.playing && self.elapsed > 0 && self.status == "正在缓冲" { self.status = "" }
        self.publish()
      }
    }
  }
  private var feed: RecommendationFeed? {
    willSet { feed?.onPlayback = nil }
  }

  func prefetchQueue(near index: Int) {
    feed?.prefetch(near: index)
  }

  func select(_ tracks: [Media], at i: Int, feed: RecommendationFeed? = nil) {
    guard tracks.indices.contains(i) else { return }
    report()
    self.feed = feed
    feed?.onPlayback = { [weak self] fresh in
      self?.queue += fresh
      self?.changed?()
    }
    queue = tracks
    index = i
    history = []
    load()
  }
  func play(at i: Int) {
    guard queue.indices.contains(i) else { return }
    if i == index {
      if !playing { toggle() }
      return
    }
    report()
    if mode == 1 { history.append(index) }
    index = i
    load()
  }
  private func report(completed: Bool = false) {
    guard !reported, let song = current, elapsed >= 10 || completed, let client = music else {
      return
    }
    reported = true
    let t = Int(elapsed)
    Task {
      _ = try? await client.api(
        "music/mark_played",
        ["media_item": song.raw, "fully_played": completed, "seconds_played": t])
    }
  }
  func stop() {
    revision = UUID()
    loading?.cancel()
    for n in notifications { NotificationCenter.default.removeObserver(n) }
    notifications = []
    observation = nil
    av.pause()
    av.replaceCurrentItem(with: nil)
    feed = nil
    quality = nil
    queue = []
    cover = nil
    nowArtwork = nil
    lyricTask?.cancel()
    document = nil
    lyricID = UUID()
    lyricsLoading = false
    lines = []
    plain = ""
    status = ""
    MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    changed?()
  }
  func toggleRemote() {
    let now = CACurrentMediaTime()
    guard now - lastRemoteToggle > 0.18 else { return }
    lastRemoteToggle = now
    toggle()
  }
  func toggle() {
    guard current != nil else { return }
    if status == "正在连接音源" { return }
    if av.currentItem == nil || av.currentItem?.status == .failed
      || (duration > 0 && elapsed >= duration - 0.3 && !playing)
    {
      load()
      return
    }
    if playing { av.pause() } else { av.play() }
    publish()
  }
  func skip(_ direction: Int, ended: Bool = false) {
    guard current != nil else { return }
    report(completed: ended)
    if ended && mode == 2 {
      load()
      return
    }
    if direction > 0, index == queue.count - 1, mode != 1, let feed, feed.hasMore {
      let id = revision
      Task {
        guard revision == id else { return }
        if index == queue.count - 1 { await feed.next() }
        guard revision == id else { return }
        if index + 1 < queue.count {
          index += 1
          load()
        } else if feed.hasMore {
          status = "推荐加载失败，按下一首重试"
          changed?()
        } else {
          skip(direction, ended: ended)
        }
      }
      return
    }
    if mode == 1 && queue.count > 1 {
      if direction < 0, let last = history.popLast() {
        index = last
      } else {
        history.append(index)
        index = (index + Int.random(in: 1..<queue.count)) % queue.count
      }
    } else {
      if ended && mode == 0 && index == queue.count - 1 {
        av.pause()
        status = "播放结束"
        publish()
        return
      }
      index = (index + direction + queue.count) % queue.count
    }
    load()
  }
  func seek(_ delta: Double) {
    guard duration > 0 else { return }
    av.seek(
      to: CMTime(seconds: min(max(0, elapsed + delta), duration - 0.1), preferredTimescale: 600)
    ) { [weak self] finished in
      if finished { Task { @MainActor in self?.publish() } }
    }
  }
  func favorite() {
    guard let item = current else { return }
    let value = !like
    let version = revision
    Task {
      do {
        _ = try await music.api("music/favorites/set_item", ["item": item.raw, "favorite": value])
        if revision == version {
          like = value
          queue[index].raw["favorite"] = value
          changed?()
        }
      } catch {
        if revision == version {
          status = "收藏更新失败"
          changed?()
        }
      }
    }
  }
  private func load() {
    guard let song = current, let client = music else { return }
    quality = nil
    prefetchQueue(near: index)
    loading?.cancel()
    let id = UUID()
    revision = id
    notifications.forEach { NotificationCenter.default.removeObserver($0) }
    notifications = []
    observation = nil
    av.pause()
    av.replaceCurrentItem(with: nil)
    lyricTask?.cancel()
    document = nil
    lyricID = UUID()
    lyricsLoading = true
    lines = []
    plain = ""
    cover = nil
    nowArtwork = nil
    like = song.raw["favorite"] as? Bool ?? false
    reported = false
    status = "正在连接音源"
    publish()
    Task {
      let image = await client.artwork(song, size: 1024)
      if id == revision {
        cover = image
        if let image { nowArtwork = MPMediaItemArtwork(boundsSize: image.size) { _ in image } }
        publish()
      }
    }
    lyricTask = Task {
      // Ask the bridge for real word boundaries. Older bridges return 404.
      if let result = try? await client.post("luma/lyrics", ["uri": song.uri]) as? JSON,
        let text = result["qrc"] as? String, !text.isEmpty,
        let parsed = try? await LyricsParser().parseAsync(text),
        parsed.document.effectiveTimingMode == .word, !parsed.document.isEmpty
      {
        guard id == revision, !Task.isCancelled else { return }
        document = parsed.document
        lines = parsed.document.groups.map { Line(seconds: $0.main.range.start, text: $0.main.text) }
        lyricID = UUID()
        lyricsLoading = false
        changed?()
        return
      }
      guard id == revision, !Task.isCancelled else { return }
      let lyric = try? await client.api("metadata/get_track_lyrics", ["track": song.raw]) as? [Any]
      let unsynced = lyric?.first as? String ?? ""
      let timed = lyric?.last as? String ?? ""
      let source = timed.isEmpty ? unsynced : timed
      let parsed = try? await LyricsParser().parseAsync(source)
      guard id == revision, !Task.isCancelled else { return }
      plain = unsynced
      lines = Line.parse(source)
      if let parsed, !parsed.document.isEmpty, !lines.isEmpty || parsed.document.isWordTimed {
        document = parsed.document
      }
      lyricID = UUID()
      lyricsLoading = false
      changed?()
    }
    loading = Task {
      do {
        let response = try await client.post("luma/stream/info", ["uri": song.uri]) as? JSON
        guard let path = response?["path"] as? String, path.hasPrefix("/luma/stream/"),
          let url = URL(string: path, relativeTo: client.base)?.absoluteURL
        else { throw Failure("未取得音频地址") }
        guard id == revision else { return }
        try AVAudioSession.sharedInstance().setActive(true)
        let item = AVPlayerItem(url: url)
        quality = StreamQuality(format: response?["format"] as? String)
        observation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
          Task { @MainActor in
            guard let self, self.revision == id else { return }
            if item.status == .failed {
              self.quality = nil
              self.status = "音频加载失败，按播放键重试"
              self.changed?()
            }
          }
        }
        notifications.append(
          NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
          ) { [weak self] _ in
            Task { @MainActor in if self?.revision == id { self?.skip(1, ended: true) } }
          })
        notifications.append(
          NotificationCenter.default.addObserver(
            forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main
          ) { [weak self] _ in
            Task { @MainActor in
              if let self, self.revision == id {
                self.av.replaceCurrentItem(with: nil)
                self.quality = nil
                self.status = "连接已中断，按播放键重试"
                self.changed?()
              }
            }
          })
        status = "正在缓冲"
        av.replaceCurrentItem(with: item)
        av.play()
        publish()
        // Read the same asset AVPlayer is using. Never use a track's catalog maximum.
        if quality == .mp3(nil),
          let track = try? await item.asset.loadTracks(withMediaType: .audio).first,
          let rate = try? await track.load(.estimatedDataRate),
          !Task.isCancelled, revision == id, av.currentItem === item, item.status != .failed
        {
          quality = StreamQuality(format: "mp3", estimatedBitRate: rate)
          changed?()
        }
      } catch {
        if id == revision {
          status = error.localizedDescription
          changed?()
        }
      }
    }
  }
  func publish() {
    guard let song = current else { return }
    var info: JSON = [
      MPMediaItemPropertyTitle: song.name, MPMediaItemPropertyArtist: song.artist,
      MPNowPlayingInfoPropertyElapsedPlaybackTime: elapsed,
      MPMediaItemPropertyPlaybackDuration: duration,
      MPNowPlayingInfoPropertyPlaybackRate: av.rate,
    ]
    if let nowArtwork { info[MPMediaItemPropertyArtwork] = nowArtwork }
    MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    changed?()
  }
}
