internal import Byte

extension IETF.RFC.`1951` {

    struct Block {

        private(set) var range: Range<Int>
        private(set) var counts: Counts
        private var tokens: [LZ77Token]

        init(_ tokens: [LZ77Token], range: Range<Int>) {
            self.range = range
            self.tokens = tokens
            counts = Counts(tokens, bytes: range.count)
        }
    }
}

extension IETF.RFC.`1951`.Block {

    static let largest = 131_072

    static let longest = 524_288

    mutating func slide(by count: Int) {
        range = (range.lowerBound &- count)..<(range.upperBound &- count)
    }

    mutating func absorb(_ next: Self, always: Bool) -> Bool {
        guard tokens.count + next.tokens.count <= Self.largest,
            next.range.upperBound &- range.lowerBound <= Self.longest,
            always || (counts.isStored && next.counts.isStored)
        else { return false }
        let joined = counts.joined(with: next.counts)
        guard joined.size(phase: 0) <= counts.size(phase: 0) &+ next.counts.size(phase: 0) else { return false }
        range = range.lowerBound..<next.range.upperBound
        counts = joined
        tokens += next.tokens
        return true
    }

    func write(_ input: [Byte], isFinal: Bool, into writer: inout IETF.RFC.`1951`.BitWriter) {
        let smallest = counts.size(phase: writer.phase)
        writer.reserve(smallest / 8 + 8)
        if let codes = counts.codes, smallest == counts.dynamicSize {
            writer.writeBit(isFinal ? 1 : 0)
            writer.writeBits(2, count: 2)
            codes.write(into: &writer)
            IETF.RFC.`1951`.encode(tokens, codes.literals, codes.distances, into: &writer)
        } else if smallest == counts.fixedSize {
            IETF.RFC.`1951`.encodeFixedHuffmanBlock(tokens: tokens, isFinal: isFinal, into: &writer)
        } else {
            IETF.RFC.`1951`.encodeStored(input[range], isFinal: isFinal, into: &writer)
        }
    }
}
