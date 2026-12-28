import Byte
import Random

@testable import IETF_RFC_1951

extension Corpus {

    static func pieces(of bytes: [Byte], upTo largest: Int, using rng: inout Random.Splitmix64) -> [ArraySlice<Byte>] {
        var pieces: [ArraySlice<Byte>] = []
        var rest = bytes[...]
        while !rest.isEmpty {
            let piece = rest.prefix(Int.random(in: 0...largest, using: &rng))
            rest = rest.dropFirst(piece.count)
            pieces.append(piece)
        }
        return pieces
    }

    static func deflated(
        _ pieces: [ArraySlice<Byte>],
        level: IETF.RFC.`1951`.Level = .balanced,
        window: IETF.RFC.`1951`.Window = .largest
    ) -> [Byte] {
        var compressor = IETF.RFC.`1951`.Compressor(level: level, window: window)
        var output: [Byte] = []
        for piece in pieces { compressor.update(piece, into: &output) }
        compressor.finish(into: &output)
        return output
    }

    static func inflated(_ pieces: [ArraySlice<Byte>]) throws(IETF.RFC.`1951`.Error) -> [Byte] {
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        for piece in pieces { try decompressor.update(piece, into: &output) }
        try decompressor.finish()
        return output
    }
}
