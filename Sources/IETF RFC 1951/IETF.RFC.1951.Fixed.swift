internal import Huffman

extension IETF.RFC.`1951` {

    static let fixedLiteralLengths: [Huffman.Length] =
        [Huffman.Length](repeating: 8, count: 144) + [Huffman.Length](repeating: 9, count: 112)
        + [Huffman.Length](repeating: 7, count: 24) + [Huffman.Length](repeating: 8, count: 8)

    static let fixedDistanceLengths = [Huffman.Length](repeating: 5, count: 32)

    static let fixedLiteralCode = code(fixedLiteralLengths)

    static let fixedDistanceCode = code(fixedDistanceLengths)

    static let fixedLiteralLengthTree = HuffmanTree(fixedLiteralCode, payload: literalLengthPayload)

    static let fixedDistanceTree = HuffmanTree(fixedDistanceCode, payload: distancePayload)

    static let fixedLiteralBook = Codebook(fixedLiteralCode, of: fixedLiteralLengths)

    static let fixedDistanceBook = Codebook(fixedDistanceCode, of: fixedDistanceLengths)

    static func code(_ lengths: [Huffman.Length]) -> Huffman.Code {
        do throws(Huffman.Error) {
            return try Huffman.Code(Huffman.Lengths(lengths))
        } catch {
            preconditionFailure("The lengths are not oversubscribed")
        }
    }
}
