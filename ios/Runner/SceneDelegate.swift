import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  override func sceneDidDisconnect(_ scene: UIScene) {
    (UIApplication.shared.delegate as? AppDelegate)?.exportFileDelivery?.sceneDidDisconnect(scene)
    super.sceneDidDisconnect(scene)
  }
}
