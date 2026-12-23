internal import Huffman

extension IETF.RFC.`1951` {

    static let fixedLiteralLengths: [UInt8] =
        [UInt8](repeating: 8, count: 144) + [UInt8](repeating: 9, count: 112)
        + [UInt8](repeating: 7, count: 24) + [UInt8](repeating: 8, count: 8)

    static let fixedDistanceLengths = [UInt8](repeating: 5, count: 32)

    static let fixedLiteralCode = code(fixedLiteralLengths)

    static let fixedDistanceCode = code(fixedDistanceLengths)

    static let fixedLiteralLengthTree = HuffmanTree(fixedLiteralCode, payload: literalLengthPayload)

    static let fixedDistanceTree = HuffmanTree(fixedDistanceCode, payload: distancePayload)

    static let fixedLiteralBook = Codebook(fixedLiteralCode, count: fixedLiteralLengths.count)

    static let fixedDistanceBook = Codebook(fixedDistanceCode, count: fixedDistanceLengths.count)

    static func code(_ lengths: [UInt8]) -> Huffman.Code {
        do throws(Huffman.Error) {
            return try Huffman.Code(Huffman.Lengths(lengths))
        } catch {
            preconditionFailure("The lengths are not oversubscribed")
        }
    }

    static func lengths(_ frequencies: [UInt64], limit: UInt8) -> [UInt8] {
        do throws(Huffman.Error) {
            return try Huffman.Lengths(frequencies: frequencies, limit: limit).values
        } catch {
            preconditionFailure("The limit has room for the alphabet")
        }
    }
}
