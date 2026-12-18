import SceneKit

final class OrbitCamera {
    let node = SCNNode()
    private let center: SIMD3<Float>
    private let radius: Float
    private var yaw: Float = 0.32
    private var pitch: Float = 0.16
    private var distance: Float = 1

    init(root: SCNNode) throws {
        var minPoint = SIMD3<Float>(repeating: .infinity)
        var maxPoint = -minPoint
        root.enumerateChildNodes { child, _ in
            guard let geometry = child.geometry else { return }
            // In bind pose a joint and its inverse bind matrix map mesh coordinates
            // to world space. A skinned node's own scale can be unrelated.
            var transform = child.simdWorldTransform
            if let skin = child.skinner, let joint = skin.bones.first,
               let inverse = skin.boneInverseBindTransforms?.first {
                transform = joint.simdWorldTransform * simd_float4x4(inverse.scnMatrix4Value)
            }
            let (low, high) = geometry.boundingBox
            for x in [low.x, high.x] {
                for y in [low.y, high.y] {
                    for z in [low.z, high.z] {
                        let corner = transform * SIMD4(Float(x), Float(y), Float(z), 1)
                        let point = SIMD3(corner.x, corner.y, corner.z)
                        minPoint = simd_min(minPoint, point)
                        maxPoint = simd_max(maxPoint, point)
                    }
                }
            }
        }
        center = (minPoint + maxPoint) * 0.5
        radius = simd_reduce_max(maxPoint - minPoint) * 0.5
        guard radius.isFinite, radius > 0, simd_length(center).isFinite else { throw ModelError.empty }
        let camera = SCNCamera()
        camera.fieldOfView = 36
        camera.zNear = Double(radius) * 0.005
        camera.zFar = Double(radius) * 100
        node.camera = camera
        root.addChildNode(node)
        addLight(.ambient, 330)
        addLight(.directional, 850, x: -0.65, y: -0.65)
        addLight(.directional, 650, x: -0.4, y: 2.35)
        update()
    }

    private func addLight(_ type: SCNLight.LightType, _ power: CGFloat, x: Float = 0, y: Float = 0) {
        let light = SCNNode()
        light.light = SCNLight()
        light.light?.type = type
        light.light?.intensity = power
        light.simdEulerAngles = [x, y, 0]
        node.addChildNode(light)
    }

    func reset() {
        yaw = 0.32
        pitch = 0.16
        distance = 1
        update()
    }

    func orbit(dx: CGFloat, dy: CGFloat) {
        yaw -= Float(dx) * 0.01
        pitch = min(1.56, max(-1.56, pitch + Float(dy) * 0.01))
        update()
    }

    func zoom(_ amount: CGFloat) {
        distance = min(12, max(0.08, distance * exp(Float(amount))))
        update()
    }

    func resize(aspect: CGFloat) {
        node.camera?.projectionDirection = aspect < 1 ? .horizontal : .vertical
    }

    private func update() {
        node.simdEulerAngles = [-pitch, yaw, 0]
        node.simdPosition = center + node.simdWorldFront * (-radius * 4.45 * distance)
    }
}
