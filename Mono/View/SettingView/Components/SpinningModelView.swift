import SwiftUI
import SceneKit

struct SpinningModelView: UIViewRepresentable {
    
    let modelName: String
    
    static let easeOutBack: (Float) -> Float = { t in
        let c1: Float = 1.70158
        let c3: Float = c1 + 1.0
        let tMinus1 = t - 1.0
        return 1.0 + c3 * pow(tMinus1, 3) + c1 * pow(tMinus1, 2)
    }
    
    class Coordinator: NSObject {
        var rotationNode: SCNNode?
        var startPanAngle: Float = 0.0
        
        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let node = rotationNode else { return }
            
            if gesture.state == .began {
                node.removeAllActions()
                startPanAngle = node.eulerAngles.y
            }
            else if gesture.state == .changed {
                let translation = gesture.translation(in: gesture.view)
                let deltaAngle = Float(translation.x) * 0.01
                node.eulerAngles.y = startPanAngle + deltaAngle
            }
            else if gesture.state == .ended || gesture.state == .cancelled {
                let velocity = gesture.velocity(in: gesture.view).x
                let currentAngle = node.eulerAngles.y
                let twoPi = Float.pi * 2
                
                var targetAngle = round(currentAngle / twoPi) * twoPi
                
                if velocity > 800 { targetAngle += twoPi }
                else if velocity < -800 { targetAngle -= twoPi }
                
                let diff = abs(targetAngle - currentAngle)
                let duration = 0.6 + Double(diff / twoPi) * 0.3
                
                let snapBack = SCNAction.rotateTo(
                    x: 0,
                    y: CGFloat(targetAngle),
                    z: 0,
                    duration: duration,
                    usesShortestUnitArc: false
                )
                
                snapBack.timingFunction = SpinningModelView.easeOutBack
                node.runAction(snapBack)
            }
        }
    }
    
    func makeCoordinator() -> Coordinator { Coordinator() }
    
    func makeUIView(context: Context) -> SCNView {
        let sceneView = SCNView()
        sceneView.backgroundColor = .clear

        sceneView.autoenablesDefaultLighting = true
        sceneView.allowsCameraControl = false
        sceneView.clipsToBounds = true
        sceneView.antialiasingMode = .multisampling4X
        sceneView.preferredFramesPerSecond = 60
        
        let scene = SCNScene()
        sceneView.scene = scene

        scene.lightingEnvironment.contents = UIColor(white: 1.0, alpha: 1.0)
        scene.lightingEnvironment.intensity = 1.0

        let camera = SCNCamera()
        camera.fieldOfView = 38
        camera.wantsHDR = false
        
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, 2.5)
        scene.rootNode.addChildNode(cameraNode)
        sceneView.pointOfView = cameraNode

        let wrapperNode = SCNNode()
        let rotationNode = SCNNode()
        let modelContainer = SCNNode()
        scene.rootNode.addChildNode(wrapperNode)
        wrapperNode.addChildNode(rotationNode)
        rotationNode.addChildNode(modelContainer)
        context.coordinator.rotationNode = rotationNode

        if let loadedScene = SCNScene(named: modelName) {
            for child in loadedScene.rootNode.childNodes {
                modelContainer.addChildNode(child)
            }
        }

        let (min, max) = modelContainer.boundingBox
        let sizeX = max.x - min.x
        let sizeY = max.y - min.y
        let sizeZ = max.z - min.z
        let maxDimension = Swift.max(sizeX, Swift.max(sizeY, sizeZ))
        modelContainer.pivot = SCNMatrix4MakeTranslation(min.x + sizeX/2, min.y + sizeY/2, min.z + sizeZ/2)
        
        let targetSize: Float = 1.3
        let scale = targetSize / maxDimension
        modelContainer.scale = SCNVector3(scale, scale, scale)

        wrapperNode.scale = SCNVector3(0.01, 0.01, 0.01)
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {

            let flyIn = SCNAction.scale(to: 1.0, duration: 1.5)
            flyIn.timingFunction = SpinningModelView.easeOutBack

            let initialSpin = SCNAction.rotateBy(
                x: 0,
                y: CGFloat.pi * 2,
                z: 0,
                duration: 4.3
            )
            initialSpin.timingFunction = SpinningModelView.easeOutBack

            wrapperNode.runAction(flyIn) {
                let scaleUp = SCNAction.scale(to: 1.05, duration: 2.0)
                scaleUp.timingMode = .easeInEaseOut
                let scaleDown = SCNAction.scale(to: 1.0, duration: 2.0)
                scaleDown.timingMode = .easeInEaseOut
                wrapperNode.runAction(.repeatForever(.sequence([scaleUp, scaleDown])))
            }
            rotationNode.runAction(initialSpin)
        }
        
        let panGesture = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        sceneView.addGestureRecognizer(panGesture)
        
        return sceneView
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {}
}
