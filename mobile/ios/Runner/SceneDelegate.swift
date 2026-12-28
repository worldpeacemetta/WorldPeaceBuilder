import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    connectionOptions.urlContexts.forEach { _ = handleWidgetURL($0.url) }
    super.scene(scene, willConnectTo: session, options: connectionOptions)
  }

  override func scene(_ scene: UIScene, openURLContexts contexts: Set<UIOpenURLContext>) {
    let otherURLs = contexts.filter { !handleWidgetURL($0.url) }
    if !otherURLs.isEmpty { super.scene(scene, openURLContexts: otherURLs) }
  }

  private func handleWidgetURL(_ url: URL) -> Bool {
    guard url.scheme == "atable-widget", let action = url.host,
          action == "log" || action == "energy" else { return false }
    (UIApplication.shared.delegate as? AppDelegate)?.receiveWidgetAction(action)
    return true
  }
}
