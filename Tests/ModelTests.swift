import AppKit
import SceneKit

@main
struct ModelTests {
    static func main() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).glb")
        defer { try? FileManager.default.removeItem(at: url) }

        let model = triangle()
        try model.write(to: url)
        for (request, width) in [(nil, 256), (64, 64)] as [(Int?, Int)] {
            let loaded = try Model(url: url, thumbnailPixels: request)
            let mesh = loaded.scene.rootNode.childNode(withName: "triangle", recursively: true)
            guard let texture = mesh?.geometry?.firstMaterial?.diffuse.contents else {
                fatalError("Missing material on the loaded triangle")
            }
            precondition((texture as! CGImage).width == width, "Unexpected texture resolution")
            let camera = loaded.camera
            let start = camera.node.simdPosition
            camera.zoom(0.5)
            camera.orbit(dx: 10, dy: 20)
            camera.reset()
            precondition(simd_distance(start, camera.node.simdPosition) < 0.0001)
        }

        try expectRejection(model.dropLast(), at: url, reason: .invalid)
        try expectRejection(triangle(uri: "albedo.png"), at: url, reason: .external)
        try expectRejection(triangle(bufferSize: 600 << 20), at: url, reason: .tooLarge)
        print("Model tests passed")
    }

    private static func expectRejection(_ data: Data, at url: URL, reason: ModelError) throws {
        try data.write(to: url)
        do {
            _ = try Model(url: url)
            fatalError("Expected the model to be rejected")
        } catch let error as ModelError {
            precondition(error == reason)
        }
    }

    private static func triangle(uri: String? = nil, bufferSize: Int = 36) -> Data {
        let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 256, pixelsHigh: 256,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        let png = bitmap.representation(using: .png, properties: [:])!
        let image = uri ?? "data:image/png;base64,\(png.base64EncodedString())"
        var json = Data("""
        {
          "asset":{"version":"2.0"}, "scene":0, "scenes":[{"nodes":[0]}],
          "nodes":[{"name":"triangle","mesh":0}],
          "meshes":[{"primitives":[{"attributes":{"POSITION":0},"material":0}]}],
          "materials":[{"pbrMetallicRoughness":{"baseColorTexture":{"index":0}}}],
          "textures":[{"source":0}], "images":[{"uri":"\(image)"}],
          "accessors":[{"bufferView":0,"componentType":5126,"count":3,"type":"VEC3",
                        "min":[0,0,0],"max":[1,1,0]}],
          "bufferViews":[{"buffer":0,"byteLength":36}],
          "buffers":[{"byteLength":\(bufferSize)}]
        }
        """.utf8)
        while !json.count.isMultiple(of: 4) { json.append(0x20) }
        let positions: [Float] = [0,0,0, 1,0,0, 0,1,0]
        let header: [UInt32] = [0x46546C67, 2, UInt32(28 + json.count + 36), UInt32(json.count), 0x4E4F534A]
        let binary: [UInt32] = [36, 0x004E4942]
        return header.withUnsafeBytes { Data($0) } + json
            + binary.withUnsafeBytes { Data($0) } + positions.withUnsafeBytes { Data($0) }
    }
}
