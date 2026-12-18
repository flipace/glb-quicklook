import Foundation

/// Check allocation sizes and resource locations before passing the file to GLTFKit2.
struct GLBContainer: Decodable {
    private struct Buffer: Decodable {
        let byteLength: Int
        let uri: String?
    }

    private struct Image: Decodable {
        let uri: String?
    }

    private let buffers: [Buffer]
    private let images: [Image]?
    private static let byteLimit = 512 << 20

    static func read(_ url: URL) throws -> Data {
        if let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size > byteLimit {
            throw ModelError.tooLarge
        }
        let data = try Data(contentsOf: url, options: .mappedIfSafe)
        guard data.count <= byteLimit else { throw ModelError.tooLarge }
        guard data.count >= 20 else { throw ModelError.invalid }

        func word(_ offset: Int) -> Int {
            let value = data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }
            return Int(UInt32(littleEndian: value))
        }

        let jsonSize = word(12)
        guard word(0) == 0x46546C67, word(4) == 2, word(8) == data.count,
              word(16) == 0x4E4F534A, jsonSize.isMultiple(of: 4), jsonSize <= data.count - 20
        else { throw ModelError.invalid }
        guard jsonSize <= 32 << 20 else { throw ModelError.tooLarge }

        let end = 20 + jsonSize
        guard let metadata = try? JSONDecoder().decode(Self.self, from: data[20..<end])
        else { throw ModelError.invalid }
        try metadata.validateResources()
        if let first = metadata.buffers.first, first.uri == nil {
            guard data.count - end >= 8, word(end + 4) == 0x004E4942,
                  word(end) <= data.count - end - 8, word(end) >= first.byteLength
            else { throw ModelError.invalid }
        }
        return data
    }

    private func validateResources() throws {
        var remaining = Self.byteLimit
        for buffer in buffers {
            if let uri = buffer.uri, !uri.hasPrefix("data:") { throw ModelError.external }
            guard buffer.byteLength > 0 else { throw ModelError.invalid }
            guard buffer.byteLength <= remaining else { throw ModelError.tooLarge }
            remaining -= buffer.byteLength
        }
        for image in images ?? [] {
            if let uri = image.uri, !uri.hasPrefix("data:") { throw ModelError.external }
        }
    }
}
