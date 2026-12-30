import UIKit

class SceneDelegate: UIResponder, UIWindowSceneDelegate {
  var window: UIWindow?

  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    guard let windowScene = scene as? UIWindowScene else { return }

    let window = UIWindow(windowScene: windowScene)
    self.window = window
    // Sign-in, sign-out and playback navigation all reach the window through App.
    App.current.window = window
    Appearance.apply(window)
    window.tintColor = mint

    if let data = Vault.read(), let account = try? JSONDecoder().decode(Music.self, from: data) {
      App.current.start(account)
    } else {
      window.rootViewController = Account()
    }

    window.makeKeyAndVisible()
  }
}
