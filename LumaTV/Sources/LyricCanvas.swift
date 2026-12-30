import MelismaBackground
import MelismaKit
import Metal
import UIKit

/// Unified full-screen FP16 Metal stage compositing the silk-fold fluid artwork
/// and word-timed lyrics in a single command buffer using hardware `plusLighter`
/// optical blending (Apple Music style).
@MainActor final class LyricStage: UIView {
  override class var layerClass: AnyClass { CAMetalLayer.self }
  private var metalLayer: CAMetalLayer { layer as! CAMetalLayer }

  private let player = Player.main
  private let metal = LyricsView(frame: .zero)
  private let fallbackHost = UIView()
  private let fallback = (0..<7).map { _ in label(36, .semibold) }
  private let loadingView = UIView()
  private let loadingSpinner = UIActivityIndicatorView(style: .medium)
  private let loadingText = label(28, .medium, UIColor.white.withAlphaComponent(0.58))
  private var backdropPass: BackdropRenderPass?
  private var attached = false
  private var installed: UUID?
  private var anchor: (media: Double, host: Double, running: Bool)?
  private var accentColor: UIColor?
  private var currentCover: UIImage?
  private(set) var active = false

  var large = false {
    didSet {
      guard large != oldValue else { return }
      configure()
    }
  }

  var lyricsRect: CGRect = .zero {
    didSet {
      guard lyricsRect != oldValue else { return }
      metal.frame = lyricsRect
      fallbackHost.frame = lyricsRect
      layoutFallbackLines()
      metal.requestCompositeFrame()
    }
  }

  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    backgroundColor = UIColor(hex: 0x090b18)

    if let device = metal.compositeDevice {
      metalLayer.device = device
      metalLayer.pixelFormat = .rgba16Float
      metalLayer.colorspace = CGColorSpace(name: CGColorSpace.extendedLinearSRGB)
      metalLayer.isOpaque = true
      metalLayer.framebufferOnly = true
      metalLayer.contentsScale = UIScreen.main.scale

      if let pass = try? BackdropRenderPass(device: device) {
        var cfg = BackdropRenderPass.Configuration()
        // 30fps fluid backdrop + 60fps lyrics inside one command buffer.
        cfg.frameStride = 2
        var bg = BackdropConfiguration.standard
        bg.saturation = 1.78
        bg.dimAmount = 0.34
        bg.shadowLift = 0.05
        bg.blurScale = 0.80
        bg.flowSpeed = 0.72
        bg.crossfadeDuration = 0.90
        cfg.backdrop = bg
        pass.configuration = cfg
        backdropPass = pass
      }
    }

    metal.isUserInteractionEnabled = false
    addSubview(metal)

    fallbackHost.isUserInteractionEnabled = false
    fallbackHost.clipsToBounds = true
    addSubview(fallbackHost)
    for line in fallback {
      line.numberOfLines = 2
      fallbackHost.addSubview(line)
    }

    loadingView.isUserInteractionEnabled = false
    loadingView.alpha = 0
    loadingSpinner.color = UIColor.white.withAlphaComponent(0.68)
    loadingText.text = "正在加载歌词…"
    loadingView.addSubview(loadingSpinner)
    loadingView.addSubview(loadingText)
    addSubview(loadingView)

    configure()
  }
  required init?(coder: NSCoder) { fatalError() }

  func setArtwork(_ image: UIImage?) {
    guard image !== currentCover else { return }
    currentCover = image
    backdropPass?.artwork = image?.cgImage
    accentColor = image?.sampleColor?.vibrantAccent
    configure()
    metal.requestCompositeFrame()
  }

  func setBackdropPlaying(_ playing: Bool) {
    let run = playing && !UIAccessibility.isReduceMotionEnabled
    backdropPass?.isPlaying = run
    if run { metal.requestCompositeFrame() }
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    metalLayer.contentsScale = window?.screen.scale ?? UIScreen.main.scale
    metal.compositeCanvasSize = bounds.size
    if !lyricsRect.isEmpty {
      metal.frame = lyricsRect
      fallbackHost.frame = lyricsRect
      layoutFallbackLines()
    }
    metal.requestCompositeFrame()
  }

  private func layoutFallbackLines() {
    let h = fallbackHost.bounds.height / 7
    let w = max(0, fallbackHost.bounds.width - 56)
    for (i, line) in fallback.enumerated() {
      line.frame = CGRect(x: 28, y: CGFloat(i) * h, width: w, height: h)
    }
    loadingView.frame = lyricsRect
    let spinnerSize: CGFloat = 34
    let textW = ceil(loadingText.intrinsicContentSize.width)
    let y = round(loadingView.bounds.height * 0.36) - 20
    loadingSpinner.frame = CGRect(x: 28, y: y + 3, width: spinnerSize, height: spinnerSize)
    loadingText.frame = CGRect(x: 28 + spinnerSize + 14, y: y, width: textW, height: 40)
  }

  private func makePalette() -> LyricsPalette {
    var r: CGFloat = 0.62, g: CGFloat = 0.74, b: CGFloat = 1.0, a: CGFloat = 1
    accentColor?.getRed(&r, green: &g, blue: &b, alpha: &a)

    // Subtle cover-aware tint mixed into luminous white so additive `plusLighter`
    // lyrics harmonize organically with the flowing silk-fold backdrop.
    let glow = LyricsColor(
      Double(0.80 + 0.20 * r),
      Double(0.80 + 0.20 * g),
      Double(0.80 + 0.20 * b),
      alpha: 1.0,
      displayP3: true)
    let softInk = LyricsColor(
      Double(0.88 + 0.12 * r),
      Double(0.88 + 0.12 * g),
      Double(0.88 + 0.12 * b),
      alpha: 0.30,
      displayP3: true)

    return LyricsPalette(
      mainActive: LyricsColor(1, 1, 1, alpha: 1.0, displayP3: true),
      mainInactive: softInk,
      lineTimingInactive: softInk.withAlphaValue(0.32),
      secondary: softInk.withAlphaValue(0.44),
      lineTimingSecondary: softInk.withAlphaValue(0.34),
      backgroundActive: LyricsColor(1, 1, 1, alpha: 0.74, displayP3: true),
      backgroundInactive: softInk.withAlphaValue(0.28),
      backgroundKaraoke: LyricsColor(1, 1, 1, alpha: 0.88, displayP3: true),
      emphasisGlow: glow,
      footer: softInk.withAlphaValue(0.32),
      backgroundBaseOpacity: 0.34,
      backgroundKaraokeOpacity: 0.56
    )
  }

  private func configure() {
    var config = LyricsConfiguration()

    // Expressive Apple Music-inspired typography: refined medium weight via native variable font axis
    config.typography.cjkFontFamily = nil
    config.typography.fontSize = large ? 66 : 48
    config.typography.fontWeight = .css(510)
    config.typography.secondaryFontSize = large ? 34 : 26
    config.typography.secondaryFontWeight = .regular

    config.layout.horizontalPadding = 28
    config.layout.lineWrapping = .balanced
    config.layout.focusPosition = 0.36
    config.layout.focusAnchor = .center
    config.layout.focusOffset = 0

    // Native FP16 additive optical blending directly over the fluid backdrop
    config.appearance.palette = makePalette()
    config.appearance.contentOpacity = 0.96
    config.appearance.inactiveRowOpacity = 0.82
    config.appearance.compositing.isOpaqueSurface = false
    config.appearance.compositing.surfaceBlendMode = .plusLighter

    // Wide liquid sweep, sculpted depth of field, and luminous sustained-syllable glow
    config.effects.highlightMode = .smooth
    config.effects.wordFadeWidth = 1.38
    config.effects.isInactiveRowScaleEnabled = true
    config.effects.inactiveRowScale = 0.90
    config.effects.isBlurEnabled = true
    config.effects.blurRadius = 1.1
    config.effects.blurRowStep = 1.15
    config.effects.maxBlurRadius = 4.2
    config.effects.isEmphasisEnabled = true
    config.effects.isGlowEnabled = true
    config.effects.glowRadiusScale = 1.25
    config.effects.glowExposure = 5.4
    config.effects.topEdgeFadeFraction = 0.15
    config.effects.bottomEdgeFadeFraction = 0.20

    // Soft organic spring cadence
    config.motion.springDuration = 0.56
    config.motion.springBounce = 0.42
    config.motion.dynamicSpringDuration = true

    config.performance.fpsCap = 60
    metal.configuration = config
    metal.requestCompositeFrame()
  }

  func activate() {
    active = true
    if let pass = backdropPass, !attached {
      attached = true
      metal.compositeCanvasSize = bounds.size
      metal.attachCheckedCompositeTarget(
        layer: metalLayer,
        needsFrame: { pass.needsFrame },
        encodeBackdrop: { commandBuffer, target, hostTime in
          pass.encode(into: target, commandBuffer: commandBuffer, hostTime: hostTime)
        }
      )
    }
    metal.automaticDisplayUpdates = true
    refresh()
    metal.requestCompositeFrame()
  }

  func deactivate() {
    active = false
    installed = nil
    anchor = nil
    setLoadingVisible(false)
    backdropPass?.isPlaying = false
    metal.automaticDisplayUpdates = false
    metal.clear()
    if attached {
      attached = false
      metal.detachCompositeTarget()
    }
    backdropPass?.releaseResources()
    metal.releaseRenderingResources()
  }

  var hasLyrics: Bool {
    player.document != nil || !player.lines.isEmpty
      || !player.plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
  }

  private func setLoadingVisible(_ visible: Bool) {
    if visible {
      if !loadingSpinner.isAnimating { loadingSpinner.startAnimating() }
    } else {
      if loadingSpinner.isAnimating { loadingSpinner.stopAnimating() }
    }
    let targetAlpha: CGFloat = visible ? 1 : 0
    if loadingView.alpha != targetAlpha {
      UIView.animate(withDuration: UIAccessibility.isReduceMotionEnabled ? 0 : 0.22) {
        self.loadingView.alpha = targetAlpha
      }
    }
  }

  func refresh() {
    guard active else { return }
    let now = CACurrentMediaTime()
    let time = player.elapsed
    let playing = player.clockRunning
    let hasMetal = backdropPass != nil

    if installed != player.lyricID {
      installed = player.lyricID
      anchor = nil
      if let document = player.document, hasMetal {
        metal.install(
          document: document, mediaDuration: player.duration > 0 ? player.duration : nil,
          time: time, playing: playing, hostTime: now)
        fallbackHost.isHidden = true
      } else {
        metal.clear()
        fallbackHost.isHidden = true
      }
      metal.requestCompositeFrame()
    }

    if player.current != nil && player.lyricsLoading && !hasLyrics {
      fallbackHost.isHidden = true
      setLoadingVisible(true)
      return
    }
    setLoadingVisible(false)

    if player.document != nil && hasMetal {
      fallbackHost.isHidden = true
      let predicted = anchor.map { $0.media + ($0.running ? now - $0.host : 0) } ?? time
      _ = metal.synchronize(
        time: time, playing: playing, seek: abs(time - predicted) > 0.45, hostTime: now)
      anchor = (time, now, playing)
      return
    }

    // Fallback presentation for plain text (when confirmed no lyrics, hide so centered vinyl mode takes over)
    let plain = player.plain.components(separatedBy: .newlines).filter { !$0.isEmpty }
    guard !player.lines.isEmpty || !plain.isEmpty else {
      fallbackHost.isHidden = true
      for line in fallback { line.text = nil }
      return
    }

    fallbackHost.isHidden = false
    let center = player.lines.lastIndex { $0.seconds <= time } ?? 0
    for (i, line) in fallback.enumerated() {
      let j = center + i - 3
      let isCenter = i == 3
      line.font = .systemFont(
        ofSize: isCenter ? (large ? 52 : 42) : (large ? 34 : 28),
        weight: isCenter ? .medium : .regular)
      line.textColor =
        isCenter ? UIColor.white : UIColor.white.withAlphaComponent(0.42)
      if !player.lines.isEmpty {
        line.text = player.lines.indices.contains(j) ? player.lines[j].text : nil
      } else {
        line.text = plain.indices.contains(i) ? plain[i] : nil
      }
    }
  }
}

private extension LyricsColor {
  func withAlphaValue(_ value: Double) -> LyricsColor {
    LyricsColor(red, green, blue, alpha: value, displayP3: usesDisplayP3)
  }
}
