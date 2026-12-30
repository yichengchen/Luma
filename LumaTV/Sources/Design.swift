import UIKit

extension UIColor {
  convenience init(hex: Int) {
    self.init(
      red: CGFloat((hex >> 16) & 255) / 255, green: CGFloat((hex >> 8) & 255) / 255,
      blue: CGFloat(hex & 255) / 255, alpha: 1)
  }
  static func pair(_ light: Int, _ dark: Int) -> UIColor {
    UIColor { UIColor(hex: $0.userInterfaceStyle == .dark ? dark : light) }
  }
  /// Boosts muddy averages into a clean, vivid accent suitable for ambient washes.
  var vibrantAccent: UIColor {
    var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
    guard getHue(&h, saturation: &s, brightness: &b, alpha: &a) else { return self }
    let cleanS = s < 0.08 ? 0.25 : min(max(s * 1.35, 0.42), 0.82)
    let cleanB = min(max(b * 1.15, 0.48), 0.86)
    return UIColor(hue: h, saturation: cleanS, brightness: cleanB, alpha: 1)
  }
}

let mint = UIColor.pair(0x5434ce, 0x94ffdc)
let ink = UIColor.pair(0xf5f6fc, 0x090b18)
let paperText = UIColor.pair(0x16152e, 0xfafaff)
let mutedText = UIColor.pair(0x565772, 0xb8bdd5)
let dangerTint = UIColor.pair(0xd92d4a, 0xff6b81)
let roseTint = UIColor.pair(0xe11d48, 0xff5c7c)

func formatClock(_ seconds: Double) -> String {
  let total = max(0, Int(seconds.isFinite ? seconds : 0))
  return String(format: "%d:%02d", total / 60, total % 60)
}

@MainActor enum Appearance {
  static let names = ["浅色", "深色", "跟随系统"]
  static var choice: Int {
    get {
      guard let raw = UserDefaults.standard.object(forKey: "appearance") as? Int else { return 1 }
      return max(0, min(2, raw))
    }
    set { UserDefaults.standard.set(newValue, forKey: "appearance") }
  }
  static func apply(_ window: UIWindow?) {
    window?.overrideUserInterfaceStyle = [UIUserInterfaceStyle.light, .dark, .unspecified][choice]
  }
}

class Brand: UIView {
  override init(frame: CGRect) {
    super.init(frame: frame)
    let logo = UIImageView(
      image: UIImage(
        systemName: "waveform",
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 36, weight: .black)))
    logo.tintColor = mint
    logo.contentMode = .scaleAspectFit
    logo.frame = CGRect(x: 0, y: 1, width: 49, height: 49)
    addSubview(logo)
    let word = label(37, .black)
    word.text = "Luma"
    word.frame = CGRect(x: 58, y: 0, width: 140, height: 48)
    addSubview(word)
    isUserInteractionEnabled = false
  }
  required init?(coder: NSCoder) { fatalError() }
}

// A procedural vinyl record where grooves & label rotate while room lighting stays fixed.
class Record: UIView {
  let centerArt = UIImageView()
  private let rotor = UIView()
  override init(frame: CGRect) {
    super.init(frame: frame)
    isUserInteractionEnabled = false
    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOpacity = 0.34
    layer.shadowRadius = 24
    layer.shadowOffset = CGSize(width: 8, height: 14)
    layer.shadowPath = UIBezierPath(ovalIn: bounds).cgPath

    // Base dark vinyl body
    let body = CAShapeLayer()
    body.path = UIBezierPath(ovalIn: bounds).cgPath
    body.fillColor = UIColor(hex: 0x0d0e17).cgColor
    layer.addSublayer(body)

    // Rotating grooves and center label
    rotor.frame = bounds
    rotor.layer.cornerRadius = bounds.width / 2
    rotor.clipsToBounds = true
    addSubview(rotor)

    let grooves = UIBezierPath()
    for x in stride(from: CGFloat(5), through: bounds.width * 0.315, by: 3.4) {
      grooves.append(UIBezierPath(ovalIn: bounds.insetBy(dx: x, dy: x)))
    }
    let rings = CAShapeLayer()
    rings.path = grooves.cgPath
    rings.fillColor = nil
    rings.lineWidth = 0.8
    rings.strokeColor = UIColor.white.withAlphaComponent(0.14).cgColor
    rotor.layer.addSublayer(rings)

    // Subtle matte outer rim
    let rim = CAShapeLayer()
    rim.path = UIBezierPath(ovalIn: bounds.insetBy(dx: 1, dy: 1)).cgPath
    rim.fillColor = nil
    rim.lineWidth = 1.2
    rim.strokeColor = UIColor.white.withAlphaComponent(0.16).cgColor
    layer.addSublayer(rim)

    // Fixed room-light conic reflection layered over the spinning grooves
    let sheen = CAGradientLayer()
    sheen.type = .conic
    sheen.frame = bounds
    sheen.startPoint = CGPoint(x: 0.5, y: 0.5)
    sheen.endPoint = CGPoint(x: 0.5, y: 0)
    sheen.colors = [
      UIColor.clear.cgColor,
      UIColor.white.withAlphaComponent(0.18).cgColor,
      UIColor.clear.cgColor,
      UIColor.clear.cgColor,
      UIColor.white.withAlphaComponent(0.24).cgColor,
      UIColor.clear.cgColor,
      UIColor.clear.cgColor,
      UIColor.white.withAlphaComponent(0.12).cgColor,
      UIColor.clear.cgColor,
    ]
    sheen.cornerRadius = bounds.width / 2
    layer.addSublayer(sheen)

    // Center artwork label (rotates with rotor, above grooves)
    let w = bounds.width * 0.33
    centerArt.frame = bounds.insetBy(dx: (bounds.width - w) / 2, dy: (bounds.height - w) / 2)
    centerArt.clipsToBounds = true
    centerArt.contentMode = .scaleAspectFill
    centerArt.layer.cornerRadius = w / 2
    centerArt.layer.borderWidth = 2
    centerArt.layer.borderColor = UIColor(hex: 0x090a12).cgColor
    centerArt.backgroundColor = mint
    rotor.addSubview(centerArt)

    let hole = UIView(frame: bounds.insetBy(dx: bounds.width / 2 - 7, dy: bounds.width / 2 - 7))
    hole.backgroundColor = ink
    hole.layer.cornerRadius = 7
    addSubview(hole)
  }
  required init?(coder: NSCoder) { fatalError() }
  func spin(_ on: Bool) {
    if on && !UIAccessibility.isReduceMotionEnabled {
      guard rotor.layer.animation(forKey: "turn") == nil else { return }
      let a = CABasicAnimation(keyPath: "transform.rotation.z")
      a.byValue = Double.pi * 2
      a.duration = 16
      a.repeatCount = .infinity
      rotor.layer.add(a, forKey: "turn")
    } else {
      rotor.layer.removeAnimation(forKey: "turn")
    }
  }
}

extension UIImage {
  var sampleColor: UIColor? {
    guard let cgImage else { return nil }
    var data = [UInt8](repeating: 0, count: 4)
    let ok = data.withUnsafeMutableBytes { ptr -> Bool in
      guard
        let ctx = CGContext(
          data: ptr.baseAddress, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
          space: CGColorSpaceCreateDeviceRGB(),
          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
      else { return false }
      ctx.interpolationQuality = .medium
      ctx.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
      return true
    }
    guard ok else { return nil }
    return UIColor(
      red: CGFloat(data[0]) / 255, green: CGFloat(data[1]) / 255, blue: CGFloat(data[2]) / 255,
      alpha: 1)
  }
}
