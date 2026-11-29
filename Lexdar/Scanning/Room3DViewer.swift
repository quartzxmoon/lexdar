import SwiftUI
import SceneKit

#if canImport(RoomPlan)
import RoomPlan

/// Orbit-and-zoom 3D view of a saved scan, drawn by the app's own scene
/// builder: shaded walls with baseboards, trimmed doors and windows, the real
/// floor outline, and the furniture RoomPlan found. This replaces Apple's
/// plain white Quick Look model as the default 3D view; the Quick Look model is
/// still available for AR.
struct Room3DViewer: UIViewRepresentable {
    let room: CapturedRoom
    var showObjects: Bool = true

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = UIColor(white: 0.08, alpha: 1)
        view.allowsCameraControl = true
        view.antialiasingMode = .multisampling4X
        view.autoenablesDefaultLighting = false

        let scene = RoomSceneBuilder.build(room: room, plan: RenovationPlan(scanID: UUID(), name: "view"),
                                           showDetectedObjects: showObjects)
        let camera = SCNNode()
        camera.camera = SCNCamera()
        camera.camera?.zNear = 0.05
        camera.camera?.zFar = 200
        let bounds = RoomSceneBuilder.bounds(of: room)
        let center = bounds.center
        let distance = max(bounds.extent, 3) * 0.9
        camera.position = SCNVector3(center.x + distance, center.y + distance, center.z + distance)
        camera.look(at: SCNVector3(center.x, center.y + 0.8, center.z))
        scene.rootNode.addChildNode(camera)

        view.scene = scene
        view.pointOfView = camera
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {}
}
#endif
