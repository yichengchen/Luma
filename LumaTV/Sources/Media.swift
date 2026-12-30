import Foundation

typealias JSON = [String: Any]
struct Failure: LocalizedError {
  let message: String
  init(_ message: String) { self.message = message }
  var errorDescription: String? { message }
}

struct Media {
  var raw: JSON
  var name: String { raw["name"] as? String ?? "未命名" }
  var uri: String { raw["uri"] as? String ?? "" }
  var kind: String { raw["media_type"] as? String ?? "track" }
  var duration: Double? {
    if let d = raw["duration"] as? Double, d.isFinite && d > 0 { return d }
    if let i = raw["duration"] as? Int, i > 0 { return Double(i) }
    return nil
  }
  var albumName: String? {
    let name = (raw["album"] as? JSON)?["name"] as? String
    return name?.isEmpty == false ? name : nil
  }
  var providerLabel: String? {
    guard let p = raw["provider"] as? String, !p.isEmpty else { return nil }
    if p.hasPrefix("qqmusic") { return "QQ 音乐" }
    return nil
  }
  var artist: String {
    let names = (raw["artists"] as? [JSON] ?? []).compactMap { $0["name"] as? String }
    return names.isEmpty
      ? (raw["owner"] as? String ?? ["artist": "歌手", "playlist": "歌单", "album": "专辑"][kind] ?? "")
      : names.joined(separator: " / ")
  }
  var cover: String? {
    for item in [raw, raw["album"] as? JSON ?? [:]] {
      let meta = item["metadata"] as? JSON
      let images = meta?["images"] as? [JSON] ?? []
      if let image =
        (images.first(where: { $0["type"] as? String == "thumb" }) ?? images.first ?? item["image"]
          as? JSON),
        let id = image["proxy_id"] as? String
      {
        return id
      }
    }
    return nil
  }
}

enum StreamQuality: Equatable {
  case flac
  case mp3(Int?)
  case other(String)

  init?(format: String?, estimatedBitRate: Float = 0) {
    switch format?.lowercased() {
    case "flac": self = .flac
    case "mp3", "mpeg":
      // QQ's two MP3 tiers. Avoid claiming a tier without a matching estimate.
      switch estimatedBitRate {
      case 310_000...330_000: self = .mp3(320)
      case 123_000...133_000: self = .mp3(128)
      default: self = .mp3(nil)
      }
    case "aac", "m4a", "wav": self = .other(format?.uppercased() ?? "")
    default: return nil
    }
  }

  var title: String {
    switch self {
    case .flac: return "无损 FLAC"
    case .mp3(let rate): return rate.map { "MP3 \($0)K" } ?? "MP3"
    case .other(let name): return name
    }
  }
}
