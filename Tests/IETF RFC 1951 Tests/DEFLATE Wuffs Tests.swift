import Byte
import Foundation
import Testing

import IETF_RFC_1951

@Suite struct `DEFLATE Wuffs Tests` {
    private typealias Refusal = IETF.RFC.`1951`.Error

    static let repository = "https://github.com/google/wuffs"
    static let commit = "f2828ab7f9c1df8ae4a0494ca623e69e0d99ef1e"
    static let licence = "MIT or Apache-2.0, a copy in Fixtures/wuffs"

    private static let inflated = [
        "backref-crosses-blocks",
        "degenerate-huffman-0-bit",
        "degenerate-huffman-1-bit",
        "distance-32768",
        "huffman-primlen-9",
    ]

    private static func bytes(_ name: String) throws -> [Byte] {
        let tests = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
        let file = tests.appendingPathComponent("Fixtures/wuffs/\(name)")
        return try Data(contentsOf: file).map { Byte($0) }
    }

    private static func pieces(of stream: [Byte]) throws(Refusal) -> [Byte] {
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        for byte in stream {
            try decompressor.update([byte], into: &output)
        }
        try decompressor.finish()
        return output
    }

    @Test(arguments: inflated)
    func `a stream of the corpus inflates to its bytes, whole and byte by byte`(name: String) throws {
        let stream = try Self.bytes("\(name).deflate")
        let expected = try Self.bytes("\(name).deflate.decompressed")
        #expect(try IETF.RFC.`1951`.decompress(stream) == expected)
        #expect(try Self.pieces(of: stream) == expected)
    }

    @Test func `distance code 31 is refused, here already for reaching before the output`() throws {
        let stream = try Self.bytes("distance-code-31.deflate")
        #expect(throws: Refusal.distanceTooFar) { try IETF.RFC.`1951`.decompress(stream) }
        #expect(throws: Refusal.distanceTooFar) { try Self.pieces(of: stream) }
    }
}
