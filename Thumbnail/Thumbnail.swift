import QuickLookThumbnailing
import SceneKit

@objc(GLBThumbnailProvider)
final class ThumbnailProvider: QLThumbnailProvider {
    // Limit peak memory when opening a folder of textured models.
    private static let queue = DispatchQueue(label: "glb.thumbnails", qos: .userInitiated)
    private static let renderer = MTLCreateSystemDefaultDevice().map { SCNRenderer(device: $0, options: nil) }

    override func provideThumbnail(for request: QLFileThumbnailRequest,
                                   _ handler: @escaping (QLThumbnailReply?, Error?) -> Void) {
        Self.queue.async {
            autoreleasepool {
                do {
                    let size = request.maximumSize
                    let image = try Self.render(request.fileURL, size: size, scale: request.scale)
                    handler(QLThumbnailReply(contextSize: size, drawing: { context in
                        context.draw(image, in: CGRect(origin: .zero, size: size))
                        return true
                    }), nil)
                } catch {
                    handler(nil, error)
                }
            }
        }
    }

    private static func render(_ url: URL, size: CGSize, scale: CGFloat) throws -> CGImage {
        guard let renderer else { throw ModelError.noGPU }
        guard size.width > 0, size.height > 0, scale > 0 else { throw ModelError.invalid }
        let factor = min(scale, 1024 / max(size.width, size.height))
        let pixels = CGSize(width: size.width * factor, height: size.height * factor)
        let edge = Int(ceil(max(pixels.width, pixels.height)))
        let model = try Model(url: url, thumbnailPixels: edge)
        model.camera.resize(aspect: size.width / size.height)
        renderer.scene = model.scene
        renderer.pointOfView = model.camera.node
        defer {
            renderer.pointOfView = nil
            renderer.scene = nil
        }
        let snapshot = renderer.snapshot(atTime: 0, with: pixels, antialiasingMode: .multisampling2X)
        guard let image = snapshot.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { throw ModelError.noGPU }
        return image
    }
}
