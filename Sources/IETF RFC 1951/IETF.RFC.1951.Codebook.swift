internal import Huffman

extension IETF.RFC.`1951` {

    struct Codebook {

        let words: [UInt32]

        init(_ code: Huffman.Code, of lengths: [Huffman.Length]) {
            words = lengths.indices.map { symbol in
                code[UInt16(truncatingIfNeeded: symbol)].map { $0.reversed | UInt32($0.length) << 16 } ?? 0
            }
        }
    }
}

extension IETF.RFC.`1951`.Codebook {

    init(_ lengths: Huffman.Lengths) throws(Huffman.Error) {
        self.init(try Huffman.Code(lengths), of: lengths.values)
    }

    func cost(_ frequencies: [UInt64]) -> Int {
        var total = 0
        for (frequency, word) in zip(frequencies, words) {
            total &+= Int(truncatingIfNeeded: frequency) &* Int(word >> 16)
        }
        return total
    }
}
