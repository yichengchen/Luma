import UIKit

func label(_ size: CGFloat, _ weight: UIFont.Weight = .medium, _ color: UIColor = paperText)
  -> UILabel
{
  let v = UILabel()
  v.font = .systemFont(ofSize: size, weight: weight)
  v.textColor = color
  v.lineBreakMode = .byTruncatingTail
  return v
}

func stack(_ items: [UIView], _ spacing: CGFloat, _ axis: NSLayoutConstraint.Axis = .vertical)
  -> UIStackView
{
  let s = UIStackView(arrangedSubviews: items)
  s.axis = axis
  s.spacing = spacing
  return s
}

extension UIView {
  func center(in parent: UIView, width: CGFloat) {
    translatesAutoresizingMaskIntoConstraints = false
    parent.addSubview(self)
    NSLayoutConstraint.activate([
      centerXAnchor.constraint(equalTo: parent.centerXAnchor),
      centerYAnchor.constraint(equalTo: parent.centerYAnchor),
      widthAnchor.constraint(equalToConstant: width),
    ])
  }
}

enum ActionTone {
  case primary
  case secondary
  case destructive
}

/// Custom focusable pill button with clear visual hierarchy across tvOS screens.
final class PillButton: UIButton {
  private let tone: ActionTone
  private let bg = UIView()
  private let titleLbl = UILabel()
  private let iconView = UIImageView()
  private var hasIcon = false

  init(
    _ title: String, symbol: String? = nil, tone: ActionTone = .secondary,
    action: @escaping () -> Void
  ) {
    self.tone = tone
    super.init(frame: .zero)
    bg.isUserInteractionEnabled = false
    bg.layer.cornerRadius = 18
    bg.layer.cornerCurve = .continuous
    bg.layer.borderWidth = 1
    addSubview(bg)

    titleLbl.isUserInteractionEnabled = false
    titleLbl.font = .systemFont(ofSize: 25, weight: .semibold)
    titleLbl.textAlignment = .center
    titleLbl.text = title
    bg.addSubview(titleLbl)

    if let symbol {
      hasIcon = true
      iconView.isUserInteractionEnabled = false
      iconView.contentMode = .scaleAspectFit
      iconView.image = UIImage(
        systemName: symbol,
        withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold))
      bg.addSubview(iconView)
    }

    layer.shadowColor = UIColor.black.cgColor
    layer.shadowOffset = CGSize(width: 0, height: 10)
    layer.shadowRadius = 18
    layer.shadowOpacity = 0

    heightAnchor.constraint(equalToConstant: 72).isActive = true
    addAction(UIAction { _ in action() }, for: .primaryActionTriggered)
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) {
      (b: PillButton, _: UITraitCollection) in b.refreshAppearance()
    }
    refreshAppearance()
  }
  required init?(coder: NSCoder) { fatalError() }

  func updateTitle(_ text: String) {
    titleLbl.text = text
    accessibilityLabel = text
    setNeedsLayout()
  }

  override func layoutSubviews() {
    super.layoutSubviews()
    bg.frame = bounds
    layer.shadowPath = UIBezierPath(roundedRect: bounds, cornerRadius: 18).cgPath
    if hasIcon {
      let textW = min(bounds.width - 72, ceil(titleLbl.intrinsicContentSize.width))
      let iconW: CGFloat = 26
      let gap: CGFloat = 10
      let totalW = iconW + gap + textW
      let startX = max(16, (bounds.width - totalW) / 2)
      iconView.frame = CGRect(x: startX, y: (bounds.height - 26) / 2, width: iconW, height: 26)
      titleLbl.frame = CGRect(x: startX + iconW + gap, y: 0, width: textW, height: bounds.height)
    } else {
      titleLbl.frame = bounds.insetBy(dx: 24, dy: 0)
    }
  }

  func refreshAppearance() {
    let dark = traitCollection.userInterfaceStyle == .dark
    if isFocused {
      switch tone {
      case .primary:
        bg.backgroundColor = mint
        bg.layer.borderColor = mint.cgColor
        let fg = dark ? UIColor(hex: 0x090b18) : UIColor.white
        titleLbl.textColor = fg
        iconView.tintColor = fg
      case .destructive:
        bg.backgroundColor = dangerTint
        bg.layer.borderColor = dangerTint.cgColor
        titleLbl.textColor = .white
        iconView.tintColor = .white
      case .secondary:
        bg.backgroundColor = dark ? UIColor.white : UIColor(hex: 0x16152e)
        bg.layer.borderColor = (dark ? UIColor.white : UIColor(hex: 0x16152e)).cgColor
        let fg = dark ? UIColor(hex: 0x090b18) : UIColor.white
        titleLbl.textColor = fg
        iconView.tintColor = fg
      }
    } else {
      switch tone {
      case .primary:
        bg.backgroundColor = mint.withAlphaComponent(dark ? 0.22 : 0.14)
        bg.layer.borderColor = mint.withAlphaComponent(dark ? 0.50 : 0.38).cgColor
        titleLbl.textColor = mint
        iconView.tintColor = mint
      case .destructive:
        bg.backgroundColor = dangerTint.withAlphaComponent(dark ? 0.16 : 0.10)
        bg.layer.borderColor = dangerTint.withAlphaComponent(dark ? 0.38 : 0.28).cgColor
        titleLbl.textColor = dangerTint
        iconView.tintColor = dangerTint
      case .secondary:
        bg.backgroundColor =
          dark
          ? UIColor.white.withAlphaComponent(0.09)
          : UIColor(hex: 0x16152e).withAlphaComponent(0.07)
        bg.layer.borderColor =
          dark
          ? UIColor.white.withAlphaComponent(0.14).cgColor
          : UIColor(hex: 0x16152e).withAlphaComponent(0.12).cgColor
        titleLbl.textColor = paperText
        iconView.tintColor = paperText
      }
    }
  }

  override func didUpdateFocus(
    in context: UIFocusUpdateContext, with coordinator: UIFocusAnimationCoordinator
  ) {
    super.didUpdateFocus(in: context, with: coordinator)
    coordinator.addCoordinatedAnimations {
      self.transform = self.isFocused ? CGAffineTransform(scaleX: 1.04, y: 1.04) : .identity
      self.layer.shadowOpacity = self.isFocused ? 0.28 : 0
      self.refreshAppearance()
    }
  }
}

func button(_ title: String, _ action: @escaping () -> Void) -> UIButton {
  PillButton(title, tone: .secondary, action: action)
}

func field(_ prompt: String) -> UITextField {
  let v = UITextField()
  v.placeholder = prompt
  v.textAlignment = .left
  v.borderStyle = .roundedRect
  v.attributedPlaceholder = NSAttributedString(
    string: prompt, attributes: [.foregroundColor: mutedText])
  v.autocapitalizationType = .none
  v.autocorrectionType = .no
  v.heightAnchor.constraint(equalToConstant: 78).isActive = true
  return v
}

class Screen: UIViewController {
  let gradient = CAGradientLayer()
  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = ink
    refreshTheme()
    registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (v: Screen, _: UITraitCollection) in
      v.refreshTheme()
    }
    gradient.startPoint = CGPoint(x: 0, y: 0)
    gradient.endPoint = CGPoint(x: 1, y: 0.85)
    view.layer.insertSublayer(gradient, at: 0)
  }
  func refreshTheme() {
    let day = traitCollection.userInterfaceStyle != .dark
    gradient.colors = (day ? [0xe4e9ff, 0xf8f8ff, 0xfdf0ed] : [0x0c2130, 0x090b18, 0x1e132c]).map {
      UIColor(hex: $0).cgColor
    }
    gradient.locations = [0, 0.51, 1]
  }
  override func viewDidLayoutSubviews() {
    super.viewDidLayoutSubviews()
    gradient.frame = view.bounds
  }
}

@main class App: UIResponder, UIApplicationDelegate, UIGestureRecognizerDelegate {
  var window: UIWindow?
  static var current: App { UIApplication.shared.delegate as! App }
  func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]? = nil
  ) -> Bool {
    window = UIWindow(frame: UIScreen.main.bounds)
    Appearance.apply(window)
    window?.tintColor = mint
    if let data = Vault.read(), let account = try? JSONDecoder().decode(Music.self, from: data) {
      start(account)
    } else {
      window?.rootViewController = Account()
    }
    window?.makeKeyAndVisible()
    return true
  }
  func start(_ account: Music) {
    let p = Player.main
    p.stop()
    p.music = account
    let tabs = UITabBarController()
    let pages: [UIViewController] = [
      Browser(), Browser("library"), Browser("search"), Listening(), Account(),
    ]
    tabs.viewControllers = zip(pages, ["首页", "音乐库", "搜索", "正在播放", "设置"]).map { page, name in
      let nav = UINavigationController(rootViewController: page)
      nav.setNavigationBarHidden(true, animated: false)
      nav.tabBarItem.title = name
      return nav
    }
    let playTap = UITapGestureRecognizer(target: self, action: #selector(handleGlobalPlayPause))
    playTap.allowedPressTypes = [NSNumber(value: UIPress.PressType.playPause.rawValue)]
    playTap.delegate = self
    tabs.view.addGestureRecognizer(playTap)
    window?.rootViewController = tabs
  }
  private func isEditingText(in view: UIView?) -> Bool {
    guard let view else { return false }
    if let field = view as? UITextField, field.isEditing { return true }
    return view.subviews.contains { isEditingText(in: $0) }
  }
  func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
    guard Player.main.current != nil,
      let tabs = window?.rootViewController as? UITabBarController,
      tabs.presentedViewController == nil,
      !isEditingText(in: tabs.view)
    else { return false }
    return true
  }
  @objc private func handleGlobalPlayPause() {
    Player.main.toggleRemote()
    if let tabs = window?.rootViewController as? UITabBarController,
      let nav = tabs.selectedViewController as? UINavigationController
    {
      (nav.topViewController as? Browser)?.refreshPlaybackIndicators()
    }
  }
  func showNowPlaying() {
    guard let tabs = window?.rootViewController as? UITabBarController else { return }
    tabs.selectedIndex = 3
    if let nav = tabs.selectedViewController as? UINavigationController {
      nav.popToRootViewController(animated: false)
      (nav.topViewController as? Listening)?.update()
    }
  }
}

class Account: Screen {
  lazy var appearance = PillButton("", symbol: "circle.lefthalf.filled", tone: .secondary) {
    [weak self] in
    Appearance.choice = (Appearance.choice + 1) % 3
    Appearance.apply(App.current.window)
    self?.updateButton()
  }
  func updateButton() {
    appearance.updateTitle("外观  ·  " + Appearance.names[Appearance.choice])
  }
  let host = field("服务器地址，例如 http://musicassistant.local:8095"), user = field("用户名 · 使用令牌时留空"), password = field("密码或个人访问令牌")
  let message = label(24, .regular, mint)
  private let panel = UIView()

  override func refreshTheme() {
    super.refreshTheme()
    let dark = traitCollection.userInterfaceStyle == .dark
    panel.backgroundColor = UIColor.pair(0xfdfdff, 0x121428).withAlphaComponent(dark ? 0.88 : 0.86)
    panel.layer.borderColor =
      UIColor.white.withAlphaComponent(dark ? 0.12 : 0.72).cgColor
  }

  override func viewDidLoad() {
    super.viewDidLoad()
    let logo = Brand()
    logo.heightAnchor.constraint(equalToConstant: 56).isActive = true
    updateButton()
    let heading = label(56, .bold)
    heading.text = tabBarController == nil ? "连接音乐库" : "服务器与账号"
    host.text = Player.main.music?.base.absoluteString
    host.keyboardType = .URL
    password.isSecureTextEntry = true
    let go = PillButton("连接 Music Assistant", symbol: "bolt.horizontal.fill", tone: .primary) {
      [weak self] in self?.connect()
    }
    message.numberOfLines = 2
    message.text = "仅连接可信网络中的服务器，登录凭证保存在本机钥匙串。"
    var items: [UIView] = [logo, heading, host, user, password, go, message, appearance]
    if tabBarController != nil {
      items.append(
        PillButton("退出本机账号", symbol: "rectangle.portrait.and.arrow.right", tone: .destructive) {
          [weak self] in self?.confirmSignOut()
        })
    }
    let box = stack(items, 20)
    panel.layer.cornerRadius = 46
    panel.layer.cornerCurve = .continuous
    panel.layer.borderWidth = 1
    panel.layer.shadowOpacity = 0.18
    panel.layer.shadowRadius = 42
    panel.layer.shadowOffset = CGSize(width: 0, height: 22)
    panel.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(panel)
    let disc = Record(frame: CGRect(x: 0, y: 0, width: 610, height: 610))
    disc.translatesAutoresizingMaskIntoConstraints = false
    view.insertSubview(disc, belowSubview: panel)
    disc.spin(true)
    box.translatesAutoresizingMaskIntoConstraints = false
    panel.addSubview(box)
    NSLayoutConstraint.activate([
      panel.centerXAnchor.constraint(equalTo: view.centerXAnchor, constant: -175),
      panel.centerYAnchor.constraint(
        equalTo: view.centerYAnchor, constant: tabBarController == nil ? 0 : 42),
      box.leadingAnchor.constraint(equalTo: panel.leadingAnchor, constant: 56),
      box.topAnchor.constraint(equalTo: panel.topAnchor, constant: 42),
      box.widthAnchor.constraint(equalToConstant: 820),
      panel.trailingAnchor.constraint(equalTo: box.trailingAnchor, constant: 56),
      panel.bottomAnchor.constraint(equalTo: box.bottomAnchor, constant: 44),
      disc.widthAnchor.constraint(equalToConstant: 610),
      disc.heightAnchor.constraint(equalToConstant: 610),
      disc.centerYAnchor.constraint(equalTo: panel.centerYAnchor),
      disc.centerXAnchor.constraint(equalTo: panel.trailingAnchor, constant: 90),
    ])
    refreshTheme()
  }

  private func confirmSignOut() {
    let alert = UIAlertController(
      title: "退出本机账号？",
      message: "将停止当前播放并清除保存在本机钥匙串中的登录凭证。",
      preferredStyle: .alert)
    alert.addAction(UIAlertAction(title: "取消", style: .cancel))
    alert.addAction(
      UIAlertAction(title: "退出账号", style: .destructive) { _ in
        Player.main.stop()
        Player.main.music = nil
        Vault.clear()
        Music.images.removeAllObjects()
        App.current.window?.rootViewController = Account()
      })
    present(alert, animated: true)
  }

  private var connecting = false
  func connect() {
    guard !connecting else { return }
    let account = user.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
    let secret = password.text ?? ""
    guard !secret.isEmpty else {
      message.text = "请输入密码或个人访问令牌"
      return
    }
    connecting = true
    message.text = "正在验证…"
    Task {
      defer { connecting = false }
      do {
        let client = try await Music.login(
          host.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "", account, secret)
        password.text = nil
        App.current.start(client)
      } catch { message.text = error.localizedDescription }
    }
  }
}
