internal import Huffman

extension IETF.RFC.`1951` {

    struct HuffmanTree: Sendable {

        private(set) var table: [UInt32]

        init(_ code: Huffman.Code, payload: (Int) -> UInt32) {
            table = [UInt32](repeating: 0, count: 1 << Self.primaryBits)
            fill(code.symbols.compactMap { symbol in code[symbol].map { (Int(symbol), $0) } }, payload: payload)
        }
    }
}

extension IETF.RFC.`1951`.HuffmanTree {

    static let primaryBits = 10

    static let link: UInt32 = 1 << 31

    private mutating func fill(
        _ words: [(symbol: Int, word: Huffman.Word)],
        payload: (Int) -> UInt32
    ) {
        let primaryMask = (1 << Self.primaryBits) - 1

        var subtableBits = [Int](repeating: 0, count: 1 << Self.primaryBits)
        for (_, word) in words where word.length > Self.primaryBits {
            let prefix = Int(word.reversed) & primaryMask
            subtableBits[prefix] = max(subtableBits[prefix], Int(word.length) - Self.primaryBits)
        }
        for (prefix, bits) in subtableBits.enumerated() where bits > 0 {
            table[prefix] = Self.link | UInt32(bits) << 16 | UInt32(table.count)
            table.append(contentsOf: repeatElement(0, count: 1 << bits))
        }

        for (symbol, word) in words {
            let length = Int(word.length)
            let entry = payload(symbol) | UInt32(length) << 16
            let reversed = Int(word.reversed)
            if length <= Self.primaryBits {
                for index in stride(from: reversed, to: 1 << Self.primaryBits, by: 1 << length) {
                    table[index] = entry
                }
            } else {
                let link = table[reversed & primaryMask]
                let offset = Int(link & 0xFFFF)
                let bits = Int((link >> 16) & 31)
                let start = reversed >> Self.primaryBits
                for index in stride(from: start, to: 1 << bits, by: 1 << (length - Self.primaryBits)) {
                    table[offset + index] = entry
                }
            }
        }
    }

    @inline(__always)
    static func decode(
        _ table: UnsafeBufferPointer<UInt32>,
        from reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> UInt32? {
        let bits = reader.buffer
        var entry = unsafe table[Int(truncatingIfNeeded: bits) & ((1 << primaryBits) - 1)]
        if entry & link != 0 {
            let width = (entry >> 16) & 31
            let index = Int(truncatingIfNeeded: (bits >> UInt64(primaryBits)) & ((1 &<< UInt64(width)) &- 1))
            entry = unsafe table[Int(entry & 0xFFFF) &+ index]
        }
        let length = Int((entry >> 16) & 31)
        guard UInt(bitPattern: length &- 1) < UInt(bitPattern: reader.available) else {
            guard length != 0 || reader.available < 15 else { throw .invalidHuffmanCode }
            return nil
        }
        reader.consume(length)
        return entry
    }
}

extension Huffman.Word {

    var reversed: UInt32 {
        var reversed: UInt32 = 0
        var remaining = bits
        for _ in 0..<length {
            reversed = reversed << 1 | remaining & 1
            remaining >>= 1
        }
        return reversed
    }
}
