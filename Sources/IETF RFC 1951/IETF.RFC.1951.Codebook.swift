internal import Huffman

extension IETF.RFC.`1951` {

    struct Codebook {

        let words: [UInt32]

        init(_ code: Huffman.Code, count: Int) {
            words = (0..<count).map { symbol in
                code[UInt16(symbol)].map { $0.reversed | UInt32($0.length) << 16 } ?? 0
            }
        }
    }
}

extension IETF.RFC.`1951`.Codebook {

    init(_ lengths: [UInt8]) {
        self.init(IETF.RFC.`1951`.code(lengths), count: lengths.count)
    }

    func cost(_ frequencies: [UInt64]) -> Int {
        var total = 0
        for index in 0..<min(frequencies.count, words.count) {
            total += Int(frequencies[index]) * Int(words[index] >> 16)
        }
        return total
    }
}
