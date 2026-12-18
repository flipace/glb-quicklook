import GLTFKit2
import ImageIO
import SceneKit

enum ModelError: LocalizedError {
    case invalid, empty, tooLarge, external, noGPU

    var errorDescription: String? {
        switch self {
        case .invalid: "This file is not a valid binary glTF 2.0 model."
        case .empty: "The default scene has no visible geometry."
        case .tooLarge: "This model exceeds the Quick Look memory budget."
        case .external: "Preview requires embedded textures and buffers."
        case .noGPU: "Metal rendering is unavailable."
        }
    }
}

struct Model {
    let scene: SCNScene
    let animations: [GLTFSCNAnimation]
    let camera: OrbitCamera

    init(url: URL, thumbnailPixels: Int? = nil) throws {
        let data = try GLBContainer.read(url)
        let asset = try GLTFAsset(data: data, options: [:])
        if thumbnailPixels != nil { asset.animations = [] }
        try Self.prepareTextures(asset, thumbnailPixels: thumbnailPixels)
        let source = GLTFSCNSceneSource(asset: asset)
        guard let scene = source.defaultScene ?? source.scenes.first else { throw ModelError.empty }
        self.scene = scene
        animations = source.animations
        camera = try OrbitCamera(root: scene.rootNode)
    }

    // Bound the total decoded pixels and reuse images shared by different samplers.
    private static func prepareTextures(_ asset: GLTFAsset, thumbnailPixels: Int?) throws {
        guard !asset.textures.isEmpty else { return }
        let budget = thumbnailPixels == nil ? 24_000_000 : 2_000_000
        let maxEdge = thumbnailPixels.map { min(512, max(1, $0)) } ?? 2048
        let limit = min(maxEdge, Int(sqrt(Double(budget) / Double(asset.textures.count))))
        let options: CFDictionary = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: max(1, limit),
            kCGImageSourceShouldCacheImmediately: true
        ] as CFDictionary

        var decoded = [ObjectIdentifier: GLTFImage]()
        for texture in asset.textures {
            guard let image = texture.webpSource ?? texture.source else { continue }
            let key = ObjectIdentifier(image)
            if decoded[key] == nil {
                decoded[key] = try autoreleasepool {
                    let bytes = try imageData(image)
                    guard let source = CGImageSourceCreateWithData(bytes as CFData, nil),
                          let result = CGImageSourceCreateThumbnailAtIndex(source, 0, options)
                    else { throw ModelError.invalid }
                    return GLTFImage(cgImage: result)
                }
            }
            texture.source = decoded[key]
            texture.webpSource = nil
        }
    }

    private static func imageData(_ image: GLTFImage) throws -> Data {
        if let url = image.uri, url.scheme == "data" { return try Data(contentsOf: url) }
        guard let view = image.bufferView, let bytes = view.buffer.data,
              view.offset >= 0, view.length > 0, view.offset <= bytes.count - view.length
        else { throw ModelError.invalid }
        return bytes[view.offset..<(view.offset + view.length)]
    }
}
