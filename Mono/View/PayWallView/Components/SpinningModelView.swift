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
    
    // MARK: - Coordinator
    class Coordinator: NSObject {
        weak var rotationNode: SCNNode?
        var startPanAngle: Float = 0.0
        
        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let node = rotationNode else { return }
            
            switch gesture.state {
            case .began:
                node.removeAllActions()
                startPanAngle = node.eulerAngles.y
                
            case .changed:
                let translation = gesture.translation(in: gesture.view)
                let deltaAngle = Float(translation.x) * 0.01
                node.eulerAngles.y = startPanAngle + deltaAngle
                
            case .ended, .cancelled:
                let velocity = gesture.velocity(in: gesture.view).x
                let currentAngle = node.eulerAngles.y
                let twoPi = Float.pi * 2
                
                var targetAngle = round(currentAngle / twoPi) * twoPi
                if velocity > 800 { targetAngle += twoPi }
                else if velocity < -800 { targetAngle -= twoPi }
                
                let diff = abs(targetAngle - currentAngle)
                let duration = 0.6 + Double(diff / twoPi) * 0.3
                
                let snapBack = SCNAction.rotateTo(
                    x: 0, y: CGFloat(targetAngle), z: 0,
                    duration: duration,
                    usesShortestUnitArc: false
                )
                snapBack.timingFunction = SpinningModelView.easeOutBack
                node.runAction(snapBack)
                
            default: break
            }
        }
    }
    
    func makeCoordinator() -> Coordinator { Coordinator() }
    
    // MARK: - UIViewRepresentable
    func makeUIView(context: Context) -> SCNView {
        let sceneView = SCNView()
        setupSceneView(sceneView)
        
        let scene = SCNScene()
        sceneView.scene = scene

        scene.lightingEnvironment.contents = UIColor(white: 1.0, alpha: 1.0)
        setupCamera(in: scene, sceneView: sceneView)

        let wrapperNode = SCNNode()
        let rotationNode = SCNNode()
        let modelContainer = SCNNode()
        
        scene.rootNode.addChildNode(wrapperNode)
        wrapperNode.addChildNode(rotationNode)
        rotationNode.addChildNode(modelContainer)
        context.coordinator.rotationNode = rotationNode

        loadAndCenterModel(named: modelName, into: modelContainer)

        wrapperNode.scale = SCNVector3(0.01, 0.01, 0.01)
        startInitialAnimations(wrapperNode: wrapperNode, rotationNode: rotationNode)

        let panGesture = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        sceneView.addGestureRecognizer(panGesture)
        
        return sceneView
    }
    
    func updateUIView(_ uiView: SCNView, context: Context) {}
    
    // MARK: - Private Helpers
    private func setupSceneView(_ view: SCNView) {
        view.backgroundColor = .clear
        view.autoenablesDefaultLighting = true
        view.allowsCameraControl = false
        view.clipsToBounds = true
        view.antialiasingMode = .multisampling4X
        view.preferredFramesPerSecond = 60
    }
    
    private func setupCamera(in scene: SCNScene, sceneView: SCNView) {
        let camera = SCNCamera()
        camera.fieldOfView = 38
        camera.wantsHDR = false
        
        let cameraNode = SCNNode()
        cameraNode.camera = camera
        cameraNode.position = SCNVector3(0, 0, 2.5)
        scene.rootNode.addChildNode(cameraNode)
        sceneView.pointOfView = cameraNode
    }
    
    private func loadAndCenterModel(named name: String, into container: SCNNode) {
        if let loadedScene = SCNScene(named: name) {
            for child in loadedScene.rootNode.childNodes {
                container.addChildNode(child)
            }
        }
        
        let (min, max) = container.boundingBox
        let sizeX = max.x - min.x
        let sizeY = max.y - min.y
        let sizeZ = max.z - min.z
        let maxDimension = Swift.max(sizeX, Swift.max(sizeY, sizeZ))
        
        container.pivot = SCNMatrix4MakeTranslation(min.x + sizeX/2, min.y + sizeY/2, min.z + sizeZ/2)
        
        let scale = Float(1.3) / maxDimension
        container.scale = SCNVector3(scale, scale, scale)
    }
    
    private func startInitialAnimations(wrapperNode: SCNNode, rotationNode: SCNNode) {

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { [weak wrapperNode, weak rotationNode] in
            guard let wrapper = wrapperNode, let rotation = rotationNode else { return }
            
            let flyIn = SCNAction.scale(to: 1.0, duration: 1.5)
            flyIn.timingFunction = SpinningModelView.easeOutBack
            
            let initialSpin = SCNAction.rotateBy(x: 0, y: CGFloat.pi * 2, z: 0, duration: 4.3)
            initialSpin.timingFunction = SpinningModelView.easeOutBack
            
            wrapper.runAction(flyIn) { [weak wrapper] in
                let scaleUp = SCNAction.scale(to: 1.05, duration: 2.0)
                scaleUp.timingMode = .easeInEaseOut
                let scaleDown = SCNAction.scale(to: 1.0, duration: 2.0)
                scaleDown.timingMode = .easeInEaseOut
                wrapper?.runAction(.repeatForever(.sequence([scaleUp, scaleDown])))
            }
            
            rotation.runAction(initialSpin)
        }
    }
}
