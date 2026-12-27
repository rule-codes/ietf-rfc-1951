internal import Huffman

extension IETF.RFC.`1951` {

    struct HuffmanTree: Sendable {

        private(set) var table: [UInt32]

        init(_ code: Huffman.Code, payload: (UInt16) -> UInt32) {
            table = [UInt32](repeating: 0, count: 1 << Self.primaryBits)
            fill(code, payload: payload)
        }
    }
}

extension IETF.RFC.`1951`.HuffmanTree {

    static var primaryBits: Int { 10 }

    static let link: UInt32 = 1 << 31

    private mutating func fill(_ code: Huffman.Code, payload: (UInt16) -> UInt32) {
        let primaryMask = (1 << Self.primaryBits) &- 1

        let longest = code.symbols.last.flatMap { code[$0] }.map { Int($0.length) } ?? 0
        if longest > Self.primaryBits {
            var subtableBits = [Int](repeating: 0, count: 1 << Self.primaryBits)
            for symbol in code.symbols {
                guard let word = code[symbol], word.length > Self.primaryBits else { continue }
                let prefix = Int(word.reversed) & primaryMask
                subtableBits[prefix] = max(subtableBits[prefix], Int(word.length) &- Self.primaryBits)
            }
            table.reserveCapacity(subtableBits.reduce(table.count) { $1 > 0 ? $0 &+ (1 << $1) : $0 })
            for (prefix, bits) in subtableBits.enumerated() where bits > 0 {
                table[prefix] = Self.link | UInt32(truncatingIfNeeded: bits) << 16 | UInt32(truncatingIfNeeded: table.count)
                table.append(contentsOf: repeatElement(0, count: 1 << bits))
            }
        }

        for symbol in code.symbols {
            if let word = code[symbol] {
                write(payload(symbol) | UInt32(word.length) << 16, at: word)
            }
        }
    }

    private mutating func write(_ entry: UInt32, at word: Huffman.Word) {
        let length = Int(word.length)
        let reversed = Int(word.reversed)
        if length <= Self.primaryBits {
            for index in stride(from: reversed, to: 1 << Self.primaryBits, by: 1 << length) {
                table[index] = entry
            }
        } else {
            let link = table[reversed & ((1 << Self.primaryBits) &- 1)]
            let offset = Int(link & 0xFFFF)
            let bits = Int((link >> 16) & 31)
            let start = reversed >> Self.primaryBits
            for index in stride(from: start, to: 1 << bits, by: 1 << (length &- Self.primaryBits)) {
                table[offset &+ index] = entry
            }
        }
    }

    @inline(__always)
    static func decode(
        _ table: UnsafeBufferPointer<UInt32>,
        from reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> UInt32? {
        let bits = reader.buffer
        var entry = unsafe table[Int(truncatingIfNeeded: bits) & ((1 << primaryBits) &- 1)]
        if entry & link != 0 {
            let width = (entry >> 16) & 31
            let index = Int(truncatingIfNeeded: (bits >> UInt64(truncatingIfNeeded: primaryBits)) & ((1 &<< UInt64(width)) &- 1))
            entry = unsafe table[Int(entry & 0xFFFF) &+ index]
        }
        let length = Int((entry >> 16) & 31)
        guard UInt(bitPattern: length &- 1) < UInt(bitPattern: reader.available) else {
            guard length != 0 else { throw .invalidHuffmanCode }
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
