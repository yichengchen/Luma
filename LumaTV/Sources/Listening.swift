import UIKit

/// Smooth rounded playback progress bar with luminous accent fill.
private final class ProgressTrack: UIView {
  private let track = UIView()
  private let fill = UIView()
  private var value: CGFloat = 0

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    track.layer.cornerCurve = .continuous
    fill.layer.cornerCurve = .continuous
    track.backgroundColor = UIColor.white.withAlphaComponent(0.20)
    fill.backgroundColor = UIColor.white.withAlphaComponent(0.92)
    addSubview(track)
    addSubview(fill)
  }
  required init?(coder: NSCoder) { fatalError() }

  func setProgress(_ progress: Double) {
    value = CGFloat(min(1, max(0, progress.isFinite ? progress : 0)))
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    let r = bounds.height / 2
    track.frame = bounds
    track.layer.cornerRadius = r
    let w = value > 0 ? max(bounds.height, bounds.width * value) : 0
    fill.frame = CGRect(x: 0, y: 0, width: min(bounds.width, w), height: bounds.height)
    fill.layer.cornerRadius = r
  }
}

/// Custom tvOS glassmorphic circular button with focus elevation and floating caption.
private final class TransportButton: UIButton {
  enum Style {
    case hero
    case transport
    case secondary
  }

  let buttonStyle: Style
  private let surface = UIView()
  private let iconView = UIImageView()
  private let focusCaption = UILabel()
  private var symbolPointSize: CGFloat {
    switch buttonStyle {
    case .hero: return 34
    case .transport: return 26
    case .secondary: return 23
    }
  }
  var activeTint: UIColor? { didSet { refreshAppearance() } }
  var isDimmed = false { didSet { refreshAppearance() } }
  override var isEnabled: Bool { didSet { refreshAppearance() } }
  var captionText: String = "" {
    didSet {
      focusCaption.text = captionText
      accessibilityLabel = captionText
    }
  }

  init(style: Style, symbol: String, caption: String, action: @escaping () -> Void) {
    self.buttonStyle = style
    super.init(frame: .zero)
    surface.isUserInteractionEnabled = false
    surface.layer.borderWidth = 1
    surface.layer.cornerCurve = .continuous
    addSubview(surface)

    iconView.isUserInteractionEnabled = false
    iconView.contentMode = .center
    surface.addSubview(iconView)

    focusCaption.isUserInteractionEnabled = false
    focusCaption.font = .systemFont(ofSize: 18, weight: .semibold)
    focusCaption.textAlignment = .center
    focusCaption.alpha = 0
    addSubview(focusCaption)

    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOffset = CGSize(width: 0, height: 10)
    layer.shadowRadius = 18
    layer.shadowOpacity = 0

    setSymbol(symbol)
    captionText = caption
    addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    refreshAppearance()
  }
  required init?(coder: NSCoder) { fatalError() }

  func setSymbol(_ name: String) {
    let weight: UIImage.SymbolWeight = buttonStyle == .hero ? .bold : .semibold
    let cfg = UIImage.SymbolConfiguration(pointSize: symbolPointSize, weight: weight)
    iconView.image = UIImage(systemName: name, withConfiguration: cfg)
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    surface.frame = bounds
    surface.layer.cornerRadius = bounds.height / 2
    layer.shadowPath = UIBezierPath(
      roundedRect: bounds, cornerRadius: bounds.height / 2
    ).cgPath
    iconView.frame = surface.bounds
    focusCaption.frame = CGRect(
      x: -54, y: bounds.height + 10, width: bounds.width + 108, height: 24)
  }

  func refreshAppearance() {
    let baseAlpha: CGFloat = isDimmed ? 0 : (isEnabled ? 1 : 0.34)
    surface.alpha = baseAlpha
    focusCaption.alpha = (!isDimmed && isFocused) ? 1 : 0
    layer.shadowOpacity = (!isDimmed && isFocused) ? 0.36 : 0

    if isFocused {
      surface.backgroundColor = UIColor.white
      surface.layer.borderColor = UIColor.white.cgColor
      let fg: UIColor
      if let activeTint, buttonStyle != .hero {
        fg = activeTint
      } else {
        fg = UIColor(hex: 0x0e1020)
      }
      iconView.tintColor = fg
      focusCaption.textColor = UIColor.white
    } else if buttonStyle == .hero {
      surface.backgroundColor = UIColor.white.withAlphaComponent(0.20)
      surface.layer.borderColor = UIColor.white.withAlphaComponent(0.38).cgColor
      iconView.tintColor = UIColor.white
      focusCaption.textColor = UIColor.white
    } else {
      surface.backgroundColor = UIColor.white.withAlphaComponent(0.11)
      surface.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
      iconView.tintColor = activeTint ?? UIColor.white.withAlphaComponent(0.92)
      focusCaption.textColor = UIColor.white.withAlphaComponent(0.75)
    }
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    let scale: CGFloat = buttonStyle == .hero ? 1.10 : 1.14
    coordinator.addCoordinatedAnimations {
      self.transform = self.isFocused ? CGAffineTransform(scaleX: scale, y: scale) : .identity
      self.refreshAppearance()
    }
  }
}

/// Queue row cell inside the Up Next frosted drawer.
private final class QueueRowCell: UICollectionViewCell {
  private let bg = UIView()
  private let indexLabel = label(20, .semibold, UIColor.white.withAlphaComponent(0.55))
  private let waveIcon = UIImageView()
  private let thumb = UIImageView()
  private let titleLabel = label(24, .semibold, .white)
  private let artistLabel = label(19, .regular, UIColor.white.withAlphaComponent(0.62))
  private let durationLabel = label(20, .medium, UIColor.white.withAlphaComponent(0.55))
  private var isCurrent = false
  private var task: Task<Void, Never>?

  override init(frame: CGRect) {
    super.init(frame: frame)
    bg.layer.cornerRadius = 16
    bg.layer.cornerCurve = .continuous
    bg.layer.borderWidth = 1
    contentView.addSubview(bg)

    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOffset = CGSize(width: 0, height: 8)
    layer.shadowRadius = 16
    layer.shadowOpacity = 0

    indexLabel.font = .monospacedDigitSystemFont(ofSize: 20, weight: .semibold)
    indexLabel.textAlignment = .center
    bg.addSubview(indexLabel)

    waveIcon.image = UIImage(
      systemName: "waveform",
      withConfiguration: UIImage.SymbolConfiguration(pointSize: 20, weight: .bold))
    waveIcon.contentMode = .center
    waveIcon.isHidden = true
    bg.addSubview(waveIcon)

    thumb.layer.cornerRadius = 10
    thumb.layer.cornerCurve = .continuous
    thumb.clipsToBounds = true
    thumb.contentMode = .scaleAspectFill
    thumb.backgroundColor = UIColor.white.withAlphaComponent(0.08)
    thumb.tintColor = UIColor.white.withAlphaComponent(0.65)
    bg.addSubview(thumb)

    bg.addSubview(titleLabel)
    bg.addSubview(artistLabel)

    durationLabel.font = .monospacedDigitSystemFont(ofSize: 20, weight: .medium)
    durationLabel.textAlignment = .right
    bg.addSubview(durationLabel)
    refreshAppearance()
  }
  required init?(coder: NSCoder) { fatalError() }

  override func prepareForReuse() {
    super.prepareForReuse()
    task?.cancel()
    task = nil
    isCurrent = false
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    bg.frame = bounds
    layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 16).cgPath
    let h = bounds.height
    indexLabel.frame = CGRect(x: 12, y: 0, width: 40, height: h)
    waveIcon.frame = indexLabel.frame
    thumb.frame = CGRect(x: 60, y: (h - 52) / 2, width: 52, height: 52)
    let durW: CGFloat = 78
    let textX: CGFloat = 128
    let textW = max(120, bounds.width - textX - durW - 24)
    titleLabel.frame = CGRect(x: textX, y: 14, width: textW, height: 30)
    artistLabel.frame = CGRect(x: textX, y: 45, width: textW, height: 24)
    durationLabel.frame = CGRect(x: bounds.width - durW - 18, y: 0, width: durW, height: h)
  }

  func configure(_ item: Media, index: Int, isCurrent: Bool) {
    task?.cancel()
    self.isCurrent = isCurrent
    indexLabel.text = String(format: "%02d", index + 1)
    titleLabel.text = item.name
    artistLabel.text = item.artist
    durationLabel.text = item.duration.map(formatClock)
    thumb.contentMode = .center
    thumb.image = UIImage(
      systemName: "music.note", withConfiguration: UIImage.SymbolConfiguration(pointSize: 20))
    task = Task { [weak self] in
      guard let music = Player.main.music, let cover = await music.artwork(item, size: 200),
        !Task.isCancelled
      else { return }
      self?.thumb.contentMode = .scaleAspectFill
      self?.thumb.image = cover
    }
    refreshAppearance()
  }

  func refreshAppearance() {
    indexLabel.isHidden = isCurrent
    waveIcon.isHidden = !isCurrent
    let accent = UIColor(hex: 0x94ffdc)
    if isFocused {
      bg.backgroundColor = UIColor.white
      bg.layer.borderColor = UIColor.white.cgColor
      titleLabel.textColor = UIColor(hex: 0x0e1020)
      artistLabel.textColor = UIColor(hex: 0x454861)
      indexLabel.textColor = UIColor(hex: 0x454861)
      durationLabel.textColor = UIColor(hex: 0x454861)
      waveIcon.tintColor = UIColor(hex: 0x5434ce)
    } else if isCurrent {
      bg.backgroundColor = accent.withAlphaComponent(0.14)
      bg.layer.borderColor = accent.withAlphaComponent(0.36).cgColor
      titleLabel.textColor = accent
      artistLabel.textColor = UIColor.white.withAlphaComponent(0.70)
      indexLabel.textColor = accent
      durationLabel.textColor = UIColor.white.withAlphaComponent(0.62)
      waveIcon.tintColor = accent
    } else {
      bg.backgroundColor = UIColor.white.withAlphaComponent(0.05)
      bg.layer.borderColor = UIColor.white.withAlphaComponent(0.08).cgColor
      titleLabel.textColor = .white
      artistLabel.textColor = UIColor.white.withAlphaComponent(0.60)
      indexLabel.textColor = UIColor.white.withAlphaComponent(0.50)
      durationLabel.textColor = UIColor.white.withAlphaComponent(0.52)
      waveIcon.tintColor = accent
    }
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    coordinator.addCoordinatedAnimations {
      self.transform = self.isFocused ? CGAffineTransform(scaleX: 1.02, y: 1.02) : .identity
      self.layer.shadowOpacity = self.isFocused ? 0.28 : 0
      self.refreshAppearance()
    }
  }
}

class Listening: Screen, UICollectionViewDataSource, UICollectionViewDelegate,
  UIGestureRecognizerDelegate
{
  let p = Player.main
  let disc = Record(frame: CGRect(x: 196, y: 40, width: 440, height: 440))
  private let stage = LyricStage()
  private let bottomScrim = UIView()
  private let bottomVignette = CAGradientLayer()
  private var wide = false
  private var centeredVinyl = false
  private var lastPlaybackVisualState: Bool?
  private var queueOpen = false
  private var controlsDimmed = false
  private var idleTimer: Timer?
  private weak var nextFocusTarget: UIFocusEnvironment?

  private let content = UIView()
  private let controlsContainer = UIView()
  private let infoPanel = UIView()
  private let coverShadow = UIView()

  // Mini header shown in wide lyrics mode
  private let miniHeader = UIView()
  private let miniArt = UIImageView()
  private let miniSong = label(27, .bold, .white)
  private let miniArtist = label(22, .medium, UIColor.white.withAlphaComponent(0.68))
  private let miniProgress = ProgressTrack()
  private let miniTime = label(20, .medium, UIColor.white.withAlphaComponent(0.68))

  // Floating status pill (only visible when buffering or showing error)
  private let statusPill = UIView()
  private let statusLabel = label(21, .semibold, .white)

  // Up Next frosted drawer
  private let queueScrim = UIView()
  private let queueDrawer = UIView()
  private let queueBlur = UIVisualEffectView(effect: UIBlurEffect(style: .dark))
  private let queueTitle = label(34, .bold, .white)
  private let queueSubtitle = label(21, .medium, UIColor.white.withAlphaComponent(0.62))
  private let queueDivider = UIView()
  private let queueEmpty = label(24, .medium, UIColor.white.withAlphaComponent(0.55))
  private var queueCollection: UICollectionView!

  let art = UIImageView()
  let song = label(42, .bold, .white)
  let artist = label(27, .medium, UIColor.white.withAlphaComponent(0.70))
  private let qualityBadge = label(19, .bold, .white)
  private let miniQualityBadge = label(19, .bold, .white)
  private let progressBar = ProgressTrack()
  private let elapsedLabel = label(22, .medium, UIColor.white.withAlphaComponent(0.68))
  private let durationLabel = label(22, .medium, UIColor.white.withAlphaComponent(0.68))
  private let seekBadge = label(20, .bold, UIColor(hex: 0x94ffdc))
  private var seekBadgeTimer: Timer?

  private lazy var like = TransportButton(style: .secondary, symbol: "heart", caption: "收藏") {
    [weak self] in
    self?.wakeControls()
    self?.p.favorite()
  }
  private lazy var mode = TransportButton(
    style: .secondary, symbol: "arrow.right.to.line", caption: "顺序播放"
  ) { [weak self] in
    guard let self else { return }
    wakeControls()
    p.mode = (p.mode + 1) % 4
    update()
  }
  private lazy var back15 = TransportButton(
    style: .secondary, symbol: "gobackward.15", caption: "-15 秒"
  ) { [weak self] in
    self?.wakeControls()
    self?.flashSeekFeedback("−15s")
    Player.main.seek(-15)
  }
  private lazy var prev = TransportButton(
    style: .transport, symbol: "backward.fill", caption: "上一首"
  ) { [weak self] in
    self?.wakeControls()
    Player.main.skip(-1)
  }
  private lazy var play = TransportButton(style: .hero, symbol: "play.fill", caption: "播放") {
    [weak self] in
    self?.wakeControls()
    self?.p.toggle()
  }
  private lazy var nextTrack = TransportButton(
    style: .transport, symbol: "forward.fill", caption: "下一首"
  ) { [weak self] in
    self?.wakeControls()
    Player.main.skip(1)
  }
  private lazy var fwd15 = TransportButton(
    style: .secondary, symbol: "goforward.15", caption: "+15 秒"
  ) { [weak self] in
    self?.wakeControls()
    self?.flashSeekFeedback("+15s")
    Player.main.seek(15)
  }
  private lazy var expand = TransportButton(
    style: .secondary, symbol: "quote.bubble", caption: "大屏歌词"
  ) { [weak self] in
    self?.wakeControls()
    self?.toggleLayout()
  }
  private lazy var queueBtn = TransportButton(
    style: .secondary, symbol: "list.bullet", caption: "待播列表"
  ) { [weak self] in
    guard let self else { return }
    self.setQueueOpen(!self.queueOpen)
  }

  override var preferredFocusEnvironments: [UIFocusEnvironment] {
    if queueOpen, let queueCollection { return [queueCollection] }
    if let target = nextFocusTarget { return [target] }
    return [play]
  }

  deinit {
    idleTimer?.invalidate()
    seekBadgeTimer?.invalidate()
  }

  private func flashSeekFeedback(_ text: String) {
    seekBadgeTimer?.invalidate()
    seekBadge.text = text
    seekBadge.alpha = 1
    seekBadge.transform = CGAffineTransform(scaleX: 0.92, y: 0.92)
    UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.16) {
      self.seekBadge.transform = .identity
    }
    seekBadgeTimer = Timer.scheduledTimer(withTimeInterval: 0.75, repeats: false) { [weak self] _ in
      Task { @MainActor in
        UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.25) {
          self?.seekBadge.alpha = 0
        }
      }
    }
  }

  private var transportButtons: [TransportButton] {
    [like, mode, back15, prev, play, nextTrack, fwd15, expand, queueBtn]
  }

  private func targetLyricsRect() -> CGRect {
    let local: CGRect
    if wide {
      local =
        controlsDimmed
        ? CGRect(x: 120, y: 92, width: 1480, height: 764)
        : CGRect(x: 120, y: 92, width: 1480, height: 616)
    } else {
      local =
        controlsDimmed
        ? CGRect(x: 700, y: 0, width: 1020, height: 856)
        : CGRect(x: 700, y: 0, width: 1020, height: 710)
    }
    return local.offsetBy(dx: content.frame.minX, dy: content.frame.minY)
  }

  // MARK: - Ambient Auto-Hide Controls

  @objc private func handleWakePress() {
    if !queueOpen { wakeControls() }
  }

  func gestureRecognizer(
    _ gestureRecognizer: UIGestureRecognizer,
    shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
  ) -> Bool { true }

  private func wakeControls(reschedule: Bool = true) {
    idleTimer?.invalidate()
    idleTimer = nil
    if controlsDimmed {
      controlsDimmed = false
      stage.lyricsRect = targetLyricsRect()
      let animated = !UIAccessibility.isReduceMotionEnabled
      UIView.animate(
        withDuration: animated ? 0.28 : 0, delay: 0,
        options: [.curveEaseOut, .beginFromCurrentState]
      ) {
        self.transportButtons.forEach { $0.isDimmed = false }
        self.bottomScrim.alpha = 1
        if self.wide { self.miniHeader.alpha = 1 }
      }
    }
    if reschedule && p.playing && !queueOpen {
      idleTimer = Timer.scheduledTimer(withTimeInterval: 5.5, repeats: false) { [weak self] _ in
        Task { @MainActor in self?.dimControlsIfIdle() }
      }
    }
  }

  private func dimControlsIfIdle() {
    guard p.playing, !queueOpen, viewIfLoaded?.window != nil else { return }
    controlsDimmed = true
    stage.lyricsRect = targetLyricsRect()
    let animated = !UIAccessibility.isReduceMotionEnabled
    UIView.animate(
      withDuration: animated ? 0.65 : 0, delay: 0,
      options: [.curveEaseInOut, .beginFromCurrentState]
    ) {
      // Dim inner surfaces instead of setting container alpha = 0 so tvOS focus
      // stays valid and pressing Down from anywhere reliably wakes the controls.
      self.transportButtons.forEach { $0.isDimmed = true }
      self.bottomScrim.alpha = 0
      if self.wide { self.miniHeader.alpha = 0.28 }
    }
  }

  // MARK: - Layout Modes (Standard / Wide Lyrics / Centered Vinyl)

  func toggleLayout() {
    guard !centeredVinyl else { return }
    wide.toggle()
    expand.captionText = wide ? "标准布局" : "大屏歌词"
    expand.setSymbol(wide ? "rectangle.compress.vertical" : "quote.bubble")
    expand.activeTint = wide ? UIColor(hex: 0x94ffdc) : nil
    let animated = !UIAccessibility.isReduceMotionEnabled
    stage.large = wide
    stage.lyricsRect = targetLyricsRect()
    UIView.animate(
      withDuration: animated ? 0.42 : 0, delay: 0,
      options: [.curveEaseInOut, .beginFromCurrentState]
    ) {
      self.infoPanel.alpha = self.wide ? 0 : 1
      self.miniHeader.alpha = self.wide ? (self.controlsDimmed ? 0.28 : 1) : 0
    }
  }

  private func applyCenteredVinylMode(_ centered: Bool, animated: Bool) {
    let changed = centeredVinyl != centered
    centeredVinyl = centered

    if centered && wide {
      wide = false
      stage.large = false
      stage.lyricsRect = targetLyricsRect()
      miniHeader.alpha = 0
      infoPanel.alpha = 1
    }

    expand.isEnabled = !centered
    expand.captionText = centered ? "暂无歌词" : (wide ? "标准布局" : "大屏歌词")
    expand.setSymbol(wide ? "rectangle.compress.vertical" : "quote.bubble")
    expand.activeTint = (!centered && wide) ? UIColor(hex: 0x94ffdc) : nil

    guard changed else { return }
    let targetCenter = centered ? CGPoint(x: 860, y: 356) : CGPoint(x: 318, y: 363)
    let targetTransform = centered ? CGAffineTransform(scaleX: 1.04, y: 1.04) : .identity
    let runAnimated = animated && !UIAccessibility.isReduceMotionEnabled
    if runAnimated {
      UIView.animate(
        withDuration: 0.62, delay: 0, usingSpringWithDamping: 0.84, initialSpringVelocity: 0.2,
        options: [.beginFromCurrentState, .allowUserInteraction]
      ) {
        self.infoPanel.center = targetCenter
        self.infoPanel.transform = targetTransform
      }
    } else {
      infoPanel.center = targetCenter
      infoPanel.transform = targetTransform
    }
  }

  // MARK: - Cover & Vinyl Play/Pause Spring Choreography

  private func applyPlaybackCoverState(_ isPlaying: Bool, animated: Bool) {
    guard lastPlaybackVisualState != isPlaying else { return }
    lastPlaybackVisualState = isPlaying
    let coverTransform = isPlaying ? .identity : CGAffineTransform(scaleX: 0.92, y: 0.92)
    let discTransform =
      isPlaying
      ? .identity
      : CGAffineTransform(translationX: -48, y: 0).scaledBy(x: 0.92, y: 0.92)
    let shadowOpacity: Float = isPlaying ? 0.52 : 0.24
    let shadowRadius: CGFloat = isPlaying ? 38 : 18
    let shadowOffset = isPlaying ? CGSize(width: 0, height: 24) : CGSize(width: 0, height: 10)

    let apply = {
      self.coverShadow.transform = coverTransform
      self.coverShadow.layer.shadowOpacity = shadowOpacity
      self.coverShadow.layer.shadowRadius = shadowRadius
      self.coverShadow.layer.shadowOffset = shadowOffset
      self.disc.transform = discTransform
    }
    if animated && !UIAccessibility.isReduceMotionEnabled {
      UIView.animate(
        withDuration: 0.56, delay: 0, usingSpringWithDamping: 0.76, initialSpringVelocity: 0.25,
        options: [.beginFromCurrentState, .allowUserInteraction],
        animations: apply)
    } else {
      apply()
    }
  }

  // MARK: - Up Next Queue Drawer

  private func setQueueOpen(_ open: Bool) {
    guard queueOpen != open else { return }
    queueOpen = open
    queueBtn.activeTint = open ? UIColor(hex: 0x94ffdc) : nil
    wakeControls(reschedule: !open)

    let animated = !UIAccessibility.isReduceMotionEnabled
    if open {
      updateQueueData(force: true)
      queueScrim.isHidden = false
      queueDrawer.isHidden = false
      queueDrawer.transform = CGAffineTransform(translationX: 84, y: 0)
      queueDrawer.alpha = 0
      queueScrim.alpha = 0
      content.isUserInteractionEnabled = false

      if p.queue.indices.contains(p.index) {
        let path = IndexPath(item: p.index, section: 0)
        queueCollection.layoutIfNeeded()
        queueCollection.scrollToItem(at: path, at: .centeredVertically, animated: false)
      }

      let show = {
        self.queueScrim.alpha = 1
        self.queueDrawer.alpha = 1
        self.queueDrawer.transform = .identity
      }
      if animated {
        UIView.animate(
          withDuration: 0.42, delay: 0, usingSpringWithDamping: 0.86, initialSpringVelocity: 0.2,
          options: [.beginFromCurrentState], animations: show)
      } else {
        show()
      }
      nextFocusTarget = queueCollection
      setNeedsFocusUpdate()
      updateFocusIfNeeded()
    } else {
      content.isUserInteractionEnabled = true
      let hide = {
        self.queueScrim.alpha = 0
        self.queueDrawer.alpha = 0
        self.queueDrawer.transform = CGAffineTransform(translationX: 72, y: 0)
      }
      let finish: (Bool) -> Void = { _ in
        guard !self.queueOpen else { return }
        self.queueScrim.isHidden = true
        self.queueDrawer.isHidden = true
        self.queueDrawer.transform = .identity
      }
      if animated {
        UIView.animate(
          withDuration: 0.26, delay: 0, options: [.curveEaseIn, .beginFromCurrentState],
          animations: hide, completion: finish)
      } else {
        hide()
        finish(true)
      }
      nextFocusTarget = queueBtn
      setNeedsFocusUpdate()
      updateFocusIfNeeded()
    }
  }

  private var displayedCount = 0
  private var displayedIndex = -1
  private var displayedURI: String?
  private func updateQueueData(force: Bool = false) {
    let count = p.queue.count
    queueEmpty.isHidden = count > 0
    if count > 0 {
      queueSubtitle.text = "第 \(min(p.index + 1, count)) / \(count) 首  ·  \(p.modeName)"
    } else {
      queueSubtitle.text = p.modeName
    }
    let sameTrack = displayedIndex == p.index && displayedURI == p.current?.uri
    if force || !sameTrack || count < displayedCount {
      queueCollection.reloadData()
    } else if count > displayedCount {
      queueCollection.insertItems(at: (displayedCount..<count).map { IndexPath(item: $0, section: 0) })
    }
    displayedCount = count
    displayedIndex = p.index
    displayedURI = p.current?.uri
  }

  // MARK: - View Lifecycle

  override func viewDidLoad() {
    super.viewDidLoad()
    // Like Apple Music tvOS, the Now Playing fluid lyrics stage is always an
    // immersive dark-surface optical canvas so `plusLighter` lyrics glow cleanly.
    overrideUserInterfaceStyle = .dark

    stage.frame = view.bounds
    stage.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.addSubview(stage)

    // Subtle bottom scrim behind the transport bar only (never covers lyrics)
    bottomScrim.isUserInteractionEnabled = false
    bottomVignette.startPoint = CGPoint(x: 0.5, y: 0)
    bottomVignette.endPoint = CGPoint(x: 0.5, y: 1)
    bottomVignette.colors = [
      UIColor.clear.cgColor,
      UIColor(hex: 0x050510).withAlphaComponent(0.36).cgColor,
    ]
    bottomScrim.layer.addSublayer(bottomVignette)
    view.addSubview(bottomScrim)

    view.addSubview(content)
    content.translatesAutoresizingMaskIntoConstraints = false
    NSLayoutConstraint.activate([
      content.widthAnchor.constraint(equalToConstant: 1720),
      content.heightAnchor.constraint(equalToConstant: 868),
      content.centerXAnchor.constraint(equalTo: view.centerXAnchor),
      content.centerYAnchor.constraint(equalTo: view.centerYAnchor, constant: 34),
    ])

    // Left column: Vinyl + Shadowed Album Art + Aligned Metadata & Progress
    infoPanel.bounds = CGRect(x: 0, y: 0, width: 636, height: 706)
    infoPanel.center = CGPoint(x: 318, y: 363)
    content.addSubview(infoPanel)

    infoPanel.addSubview(disc)

    coverShadow.bounds = CGRect(x: 0, y: 0, width: 520, height: 520)
    coverShadow.center = CGPoint(x: 260, y: 260)
    coverShadow.layer.shadowColor = UIColor.black.cgColor
    coverShadow.layer.shadowOpacity = 0.48
    coverShadow.layer.shadowRadius = 36
    coverShadow.layer.shadowOffset = CGSize(width: 0, height: 22)
    coverShadow.layer.shadowPath = UIBezierPath(
      roundedRect: coverShadow.bounds, cornerRadius: 28
    ).cgPath
    infoPanel.addSubview(coverShadow)

    art.frame = coverShadow.bounds
    art.layer.cornerRadius = 28
    art.layer.cornerCurve = .continuous
    art.clipsToBounds = true
    art.tintColor = UIColor.white.withAlphaComponent(0.85)
    art.backgroundColor = UIColor.white.withAlphaComponent(0.08)
    art.layer.borderWidth = 1
    art.layer.borderColor = UIColor.white.withAlphaComponent(0.22).cgColor
    coverShadow.addSubview(art)

    // Metadata (tight proximity group, strictly aligned to 520pt cover width)
    song.adjustsFontSizeToFitWidth = true
    song.minimumScaleFactor = 0.76
    song.frame = CGRect(x: 0, y: 546, width: 520, height: 50)
    artist.frame = CGRect(x: 0, y: 598, width: 520, height: 36)
    infoPanel.addSubview(song)
    infoPanel.addSubview(artist)
    for badge in [qualityBadge, miniQualityBadge] {
      badge.isHidden = true
      badge.textAlignment = .center
      badge.layer.cornerRadius = 9
      badge.layer.cornerCurve = .continuous
      badge.clipsToBounds = true
      badge.layer.borderWidth = 1
    }
    infoPanel.addSubview(qualityBadge)

    // Progress bar & split elapsed/duration timestamps (26pt below artist)
    progressBar.frame = CGRect(x: 0, y: 658, width: 520, height: 8)
    elapsedLabel.frame = CGRect(x: 0, y: 676, width: 180, height: 28)
    seekBadge.frame = CGRect(x: 190, y: 676, width: 140, height: 28)
    seekBadge.textAlignment = .center
    seekBadge.font = .monospacedDigitSystemFont(ofSize: 20, weight: .bold)
    seekBadge.alpha = 0
    durationLabel.frame = CGRect(x: 340, y: 676, width: 180, height: 28)
    durationLabel.textAlignment = .right
    elapsedLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .medium)
    durationLabel.font = .monospacedDigitSystemFont(ofSize: 22, weight: .medium)
    infoPanel.addSubview(progressBar)
    infoPanel.addSubview(elapsedLabel)
    infoPanel.addSubview(seekBadge)
    infoPanel.addSubview(durationLabel)

    // Wide-mode Mini Now Playing Header
    miniHeader.frame = CGRect(x: 120, y: 4, width: 1480, height: 74)
    miniHeader.layer.cornerRadius = 24
    miniHeader.layer.cornerCurve = .continuous
    miniHeader.layer.borderWidth = 1
    miniHeader.backgroundColor = UIColor.white.withAlphaComponent(0.10)
    miniHeader.layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor
    miniHeader.alpha = 0
    content.addSubview(miniHeader)

    miniArt.frame = CGRect(x: 14, y: 11, width: 52, height: 52)
    miniArt.layer.cornerRadius = 12
    miniArt.layer.cornerCurve = .continuous
    miniArt.clipsToBounds = true
    miniArt.contentMode = .scaleAspectFill
    miniArt.tintColor = UIColor.white.withAlphaComponent(0.85)
    miniHeader.addSubview(miniArt)

    miniSong.frame = CGRect(x: 82, y: 10, width: 880, height: 32)
    miniArtist.frame = CGRect(x: 82, y: 42, width: 880, height: 26)
    miniHeader.addSubview(miniSong)
    miniHeader.addSubview(miniArtist)
    miniHeader.addSubview(miniQualityBadge)

    miniProgress.frame = CGRect(x: 1020, y: 34, width: 250, height: 6)
    miniTime.frame = CGRect(x: 1286, y: 23, width: 172, height: 28)
    miniTime.textAlignment = .right
    miniTime.font = .monospacedDigitSystemFont(ofSize: 20, weight: .medium)
    miniHeader.addSubview(miniProgress)
    miniHeader.addSubview(miniTime)

    // Non-overlapping floating status toast pill
    statusPill.layer.cornerRadius = 18
    statusPill.layer.cornerCurve = .continuous
    statusPill.layer.borderWidth = 1
    statusPill.backgroundColor = UIColor(hex: 0x0e1022).withAlphaComponent(0.76)
    statusPill.layer.borderColor = UIColor.white.withAlphaComponent(0.18).cgColor
    statusPill.alpha = 0
    statusLabel.textAlignment = .center
    statusPill.addSubview(statusLabel)
    content.addSubview(statusPill)

    // Mirror-symmetric 9-button Transport Bar inside auto-hiding container
    controlsContainer.frame = CGRect(x: 0, y: 744, width: 1720, height: 124)
    content.addSubview(controlsContainer)

    let centerY: CGFloat = 54
    play.frame = CGRect(x: 860 - 43, y: centerY - 43, width: 86, height: 86)
    prev.frame = CGRect(x: play.frame.minX - 28 - 72, y: centerY - 36, width: 72, height: 72)
    nextTrack.frame = CGRect(x: play.frame.maxX + 28, y: centerY - 36, width: 72, height: 72)
    back15.frame = CGRect(x: prev.frame.minX - 24 - 64, y: centerY - 32, width: 64, height: 64)
    fwd15.frame = CGRect(x: nextTrack.frame.maxX + 24, y: centerY - 32, width: 64, height: 64)

    // Left secondary pod (width 152)
    mode.frame = CGRect(x: back15.frame.minX - 72 - 64, y: centerY - 32, width: 64, height: 64)
    like.frame = CGRect(x: mode.frame.minX - 24 - 64, y: centerY - 32, width: 64, height: 64)

    // Right secondary pod (width 152 — exact mirror symmetry)
    expand.frame = CGRect(x: fwd15.frame.maxX + 72, y: centerY - 32, width: 64, height: 64)
    queueBtn.frame = CGRect(x: expand.frame.maxX + 24, y: centerY - 32, width: 64, height: 64)

    [like, mode, back15, prev, play, nextTrack, fwd15, expand, queueBtn].forEach {
      controlsContainer.addSubview($0)
    }

    // Wake dimmed controls on any directional press (including pressing Down at the bottom edge)
    let wakeTap = UITapGestureRecognizer(target: self, action: #selector(handleWakePress))
    wakeTap.allowedPressTypes = [
      NSNumber(value: UIPress.PressType.downArrow.rawValue),
      NSNumber(value: UIPress.PressType.upArrow.rawValue),
      NSNumber(value: UIPress.PressType.leftArrow.rawValue),
      NSNumber(value: UIPress.PressType.rightArrow.rawValue),
    ]
    wakeTap.cancelsTouchesInView = false
    wakeTap.delaysTouchesBegan = false
    wakeTap.delegate = self
    view.addGestureRecognizer(wakeTap)

    setupQueueDrawer()
  }

  private func setupQueueDrawer() {
    queueScrim.backgroundColor = UIColor(hex: 0x050610).withAlphaComponent(0.55)
    queueScrim.isHidden = true
    queueScrim.alpha = 0
    view.addSubview(queueScrim)

    queueDrawer.layer.cornerRadius = 34
    queueDrawer.layer.cornerCurve = .continuous
    queueDrawer.layer.borderWidth = 1
    queueDrawer.layer.borderColor = UIColor.white.withAlphaComponent(0.16).cgColor
    queueDrawer.layer.shadowColor = UIColor.black.cgColor
    queueDrawer.layer.shadowOpacity = 0.45
    queueDrawer.layer.shadowRadius = 40
    queueDrawer.layer.shadowOffset = CGSize(width: -12, height: 18)
    queueDrawer.isHidden = true
    queueDrawer.alpha = 0
    view.addSubview(queueDrawer)

    queueBlur.layer.cornerRadius = 34
    queueBlur.layer.cornerCurve = .continuous
    queueBlur.clipsToBounds = true
    queueDrawer.addSubview(queueBlur)

    queueTitle.text = "待播列表"
    queueDivider.backgroundColor = UIColor.white.withAlphaComponent(0.12)
    queueEmpty.text = "当前待播列表为空"
    queueEmpty.textAlignment = .center

    let layout = UICollectionViewCompositionalLayout { _, _ in
      let size = NSCollectionLayoutSize(
        widthDimension: .fractionalWidth(1), heightDimension: .absolute(84))
      let item = NSCollectionLayoutItem(layoutSize: size)
      let group = NSCollectionLayoutGroup.horizontal(layoutSize: size, subitems: [item])
      let section = NSCollectionLayoutSection(group: group)
      section.interGroupSpacing = 8
      section.contentInsets = NSDirectionalEdgeInsets(top: 12, leading: 22, bottom: 28, trailing: 22)
      return section
    }
    queueCollection = UICollectionView(frame: .zero, collectionViewLayout: layout)
    queueCollection.backgroundColor = .clear
    queueCollection.dataSource = self
    queueCollection.delegate = self
    queueCollection.contentInsetAdjustmentBehavior = .never
    queueCollection.remembersLastFocusedIndexPath = false
    queueCollection.register(QueueRowCell.self, forCellWithReuseIdentifier: "queue")

    [queueTitle, queueSubtitle, queueDivider, queueCollection, queueEmpty].forEach {
      queueBlur.contentView.addSubview($0)
    }
  }

  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    stage.frame = view.bounds
    stage.lyricsRect = targetLyricsRect()
    let scrimH: CGFloat = 230
    bottomScrim.frame = CGRect(
      x: 0, y: view.bounds.height - scrimH, width: view.bounds.width, height: scrimH)
    bottomVignette.frame = bottomScrim.bounds

    queueScrim.frame = view.bounds
    let drawerW: CGFloat = 650
    let drawerTop: CGFloat = max(view.safeAreaInsets.top, 120) + 12
    let drawerFrame = CGRect(
      x: view.bounds.width - drawerW - 68, y: drawerTop,
      width: drawerW, height: view.bounds.height - drawerTop - 60)
    if queueDrawer.transform == .identity {
      queueDrawer.frame = drawerFrame
    } else {
      queueDrawer.bounds = CGRect(origin: .zero, size: drawerFrame.size)
      queueDrawer.center = CGPoint(x: drawerFrame.midX, y: drawerFrame.midY)
    }
    queueDrawer.layer.shadowPath = UIBezierPath(
      roundedRect: queueDrawer.bounds, cornerRadius: 34
    ).cgPath
    queueBlur.frame = queueDrawer.bounds
    queueTitle.frame = CGRect(x: 32, y: 28, width: drawerW - 64, height: 42)
    queueSubtitle.frame = CGRect(x: 32, y: 72, width: drawerW - 64, height: 28)
    queueDivider.frame = CGRect(x: 32, y: 112, width: drawerW - 64, height: 1)
    queueCollection.frame = CGRect(
      x: 0, y: 114, width: drawerW, height: queueDrawer.bounds.height - 114)
    queueEmpty.frame = queueCollection.frame
  }

  private lazy var backTap: UITapGestureRecognizer = {
    let tap = UITapGestureRecognizer(target: self, action: #selector(handleBack))
    tap.allowedPressTypes = [NSNumber(value: UIPress.PressType.menu.rawValue)]
    tap.allowedTouchTypes = []
    return tap
  }()

  @objc private func handleBack() {
    if queueOpen {
      setQueueOpen(false)
    } else if wide {
      wakeControls()
      toggleLayout()
    } else if let tabs = tabBarController,
      let home = tabs.viewControllers?.first as? UINavigationController
    {
      home.popToRootViewController(animated: false)
      tabs.selectedViewController = home
      tabs.setNeedsFocusUpdate()
    }
  }

  override func viewWillAppear(_ animated: Bool) {
    super.viewWillAppear(animated)
    // Include focus on the tab bar, but never intercept Back on other tabs.
    tabBarController?.view.addGestureRecognizer(backTap)
    stage.activate()
    p.changed = { [weak self] in self?.update() }
    update()
    wakeControls()
  }

  override func viewWillDisappear(_ animated: Bool) {
    backTap.view?.removeGestureRecognizer(backTap)
    super.viewWillDisappear(animated)
  }

  override func viewDidDisappear(_ animated: Bool) {
    super.viewDidDisappear(animated)
    idleTimer?.invalidate()
    idleTimer = nil
    if queueOpen { setQueueOpen(false) }
    stage.deactivate()
    disc.spin(false)
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    if !queueOpen { wakeControls() }
  }

  override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
    if controlsDimmed {
      wakeControls()
      // Swallow the first directional/select press only if it's waking the bar,
      // except menu/playPause so system navigation & pause always respond immediately.
      if !presses.contains(where: { $0.type == .menu || $0.type == .playPause }) {
        return
      }
    } else if !queueOpen {
      wakeControls()
    }
    super.pressesBegan(presses, with: event)
  }

  private func modeSymbol(for mode: Int) -> String {
    switch mode {
    case 1: return "shuffle"
    case 2: return "repeat.1"
    case 3: return "repeat"
    default: return "arrow.right.to.line"
    }
  }

  private func updateStatusToast(_ text: String) {
    let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
    let visible = !trimmed.isEmpty
    if visible {
      statusLabel.text = trimmed
      let textW = min(820, ceil(statusLabel.intrinsicContentSize.width))
      let pillW = textW + 44
      statusPill.frame = CGRect(x: (1720 - pillW) / 2, y: 714, width: pillW, height: 36)
      statusLabel.frame = statusPill.bounds.insetBy(dx: 22, dy: 0)
    }
    let targetAlpha: CGFloat = visible ? 1 : 0
    if statusPill.alpha != targetAlpha {
      UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.22) {
        self.statusPill.alpha = targetAlpha
      }
    }
  }

  private func updateQuality(_ quality: StreamQuality?) {
    guard qualityBadge.text != quality?.title else { return }
    let color = quality == .flac ? UIColor(hex: 0x94ffdc) : UIColor.white
    for badge in [qualityBadge, miniQualityBadge] {
      badge.text = quality?.title
      badge.isHidden = quality == nil
      badge.textColor = color
      badge.backgroundColor = color.withAlphaComponent(0.12)
      badge.layer.borderColor = color.withAlphaComponent(0.42).cgColor
    }
    let width = ceil(qualityBadge.intrinsicContentSize.width) + 22
    qualityBadge.frame = CGRect(x: 520 - width, y: 600, width: width, height: 32)
    artist.frame.size.width = quality == nil ? 520 : 520 - width - 16
    miniQualityBadge.frame = CGRect(x: 990 - width, y: 21, width: width, height: 32)
    miniArtist.frame.size.width = quality == nil ? 880 : 890 - width
    miniSong.frame.size.width = miniArtist.frame.width
  }

  func update() {
    guard viewIfLoaded?.window != nil || stage.active else { return }
    stage.setBackdropPlaying(p.clockRunning)
    let current = p.current

    // Vinyl disc + cover spring choreography
    disc.isHidden = p.cover == nil
    disc.spin(p.playing)
    disc.centerArt.image = p.cover
    applyPlaybackCoverState(p.playing, animated: lastPlaybackVisualState != nil)

    // Keep controls visible when paused; schedule auto-hide while playing
    if !p.playing {
      wakeControls(reschedule: false)
    } else if idleTimer == nil && !controlsDimmed && !queueOpen {
      wakeControls(reschedule: true)
    }

    let titleText = current?.name ?? "还没有播放音乐"
    let artistText = current?.artist ?? "从首页或音乐库选择一首歌"
    song.text = titleText
    artist.text = artistText
    miniSong.text = titleText
    miniArtist.text = artistText
    updateQuality(p.quality)

    stage.setArtwork(p.cover)
    if art.image !== p.cover {
      let placeholder = UIImage(
        systemName: "waveform",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 112, weight: .medium))
      art.contentMode = p.cover == nil ? .center : .scaleAspectFill
      art.image = p.cover ?? placeholder
      miniArt.contentMode = p.cover == nil ? .center : .scaleAspectFill
      miniArt.image =
        p.cover
        ?? UIImage(
          systemName: "waveform",
          withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .medium))
    }

    let ratio = p.duration > 0 ? min(1, p.elapsed / p.duration) : 0
    progressBar.setProgress(ratio)
    miniProgress.setProgress(ratio)
    let elapsedStr = formatClock(p.elapsed)
    let durationStr = formatClock(p.duration)
    elapsedLabel.text = elapsedStr
    durationLabel.text = durationStr
    miniTime.text = "\(elapsedStr) / \(durationStr)"

    play.setSymbol(p.playing ? "pause.fill" : "play.fill")
    play.captionText = p.playing ? "暂停" : "播放"

    mode.setSymbol(modeSymbol(for: p.mode))
    mode.captionText = p.modeName
    mode.activeTint = p.mode == 0 ? nil : UIColor(hex: 0x94ffdc)

    like.setSymbol(p.like ? "heart.fill" : "heart")
    like.captionText = p.like ? "已收藏" : "收藏"
    like.activeTint = p.like ? UIColor(hex: 0xff5c7c) : nil

    queueBtn.isEnabled = !p.queue.isEmpty
    if queueOpen { updateQueueData() }

    updateStatusToast(p.status)
    stage.refresh()

    // Only switch to centered vinyl focus mode when lyrics have finished loading and are confirmed absent
    let shouldCenter = (current == nil) || (!p.lyricsLoading && !stage.hasLyrics)
    applyCenteredVinylMode(shouldCenter, animated: viewIfLoaded?.window != nil)
  }

  // MARK: - Queue Collection Data Source & Delegate

  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int)
    -> Int
  { p.queue.count }

  func collectionView(_ collectionView: UICollectionView, cellForItemAt indexPath: IndexPath)
    -> UICollectionViewCell
  {
    let cell =
      collectionView.dequeueReusableCell(withReuseIdentifier: "queue", for: indexPath)
      as! QueueRowCell
    cell.configure(p.queue[indexPath.item], index: indexPath.item, isCurrent: indexPath.item == p.index)
    return cell
  }

  override func shouldUpdateFocus(in context: UIFocusUpdateContext) -> Bool {
    if queueOpen, let next = context.nextFocusedView {
      return next.isDescendant(of: queueDrawer)
    }
    return super.shouldUpdateFocus(in: context)
  }

  func collectionView(_ collectionView: UICollectionView,
    didUpdateFocusIn context: UICollectionViewFocusUpdateContext,
    with coordinator: UIFocusAnimationCoordinator
  ) {
    if let path = context.nextFocusedIndexPath { p.prefetchQueue(near: path.item) }
  }

  func indexPathForPreferredFocusedView(in collectionView: UICollectionView) -> IndexPath? {
    guard p.queue.indices.contains(p.index) else { return nil }
    return IndexPath(item: p.index, section: 0)
  }

  func collectionView(_ collectionView: UICollectionView, didSelectItemAt indexPath: IndexPath) {
    p.play(at: indexPath.item)
    setQueueOpen(false)
  }
}
