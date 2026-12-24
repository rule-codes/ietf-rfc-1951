internal import Bit_Pattern
internal import Huffman

extension IETF.RFC.`1951` {

    static let codeLengthOrder: [Int] = [
        16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15,
    ]
}

extension IETF.RFC.`1951`.Trees {

    struct Reading {

        private let literalCount: Int
        private let distanceCount: Int
        private let runCount: Int
        private var runLengths: [UInt8] = []
        private var runTable: Huffman.Table?
        private var lengths: [UInt8] = []

        init?(from reader: inout IETF.RFC.`1951`.BitReader) {
            reader.refill()
            guard let counts = reader.take(14) else { return nil }
            literalCount = Int(counts & 31) + 257
            distanceCount = Int(counts >> 5 & 31) + 1
            runCount = Int(counts >> 10) + 4
        }
    }
}

extension IETF.RFC.`1951`.Trees.Reading {

    mutating func trees(
        from reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> IETF.RFC.`1951`.Trees? {
        guard let table = try runTable(from: &reader) else { return nil }
        lengths.reserveCapacity(literalCount + distanceCount)
        while lengths.count < literalCount + distanceCount {
            guard try readRun(table, from: &reader) else { return nil }
        }
        let distances = Array(lengths.dropFirst(literalCount).prefix(distanceCount))
        return IETF.RFC.`1951`.Trees(
            literalLength: IETF.RFC.`1951`.HuffmanTree(
                try Self.code(Array(lengths.prefix(literalCount)), orThrow: .invalidLiteralLengthTree),
                payload: IETF.RFC.`1951`.literalLengthPayload
            ),
            distance: IETF.RFC.`1951`.HuffmanTree(
                try Self.code(distances.contains { $0 > 0 } ? distances : [1], orThrow: .invalidDistanceTree),
                payload: IETF.RFC.`1951`.distancePayload
            )
        )
    }

    private mutating func runTable(
        from reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> Huffman.Table? {
        if let runTable { return runTable }
        while runLengths.count < runCount {
            reader.refill()
            guard let length = reader.take(3) else { return nil }
            runLengths.append(UInt8(length))
        }
        var ordered = [UInt8](repeating: 0, count: IETF.RFC.`1951`.codeLengthOrder.count)
        for (symbol, length) in zip(IETF.RFC.`1951`.codeLengthOrder, runLengths) { ordered[symbol] = length }
        let table = Huffman.Table(try Self.code(ordered, orThrow: .invalidCodeLengthCodes), order: .lsb)
        runTable = table
        return table
    }

    private mutating func readRun(
        _ table: Huffman.Table,
        from reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> Bool {
        reader.refill()
        guard let match = table[UInt32(truncatingIfNeeded: reader.buffer)] else {
            guard reader.available < 15 else { throw .invalidHuffmanCode }
            return false
        }
        var next = reader
        guard next.take(Int(match.length)) != nil else { return false }
        let value: UInt8
        let base: Int
        let extraBits: Int
        switch match.symbol {
        case 16:
            guard let last = lengths.last else { throw .invalidLiteralLengthTree }
            (value, base, extraBits) = (last, 3, 2)

        case 17:
            (value, base, extraBits) = (0, 3, 3)

        case 18:
            (value, base, extraBits) = (0, 11, 7)

        default:
            (value, base, extraBits) = (UInt8(match.symbol), 1, 0)
        }
        guard let extra = next.take(extraBits) else { return false }
        let count = base + Int(extra)
        guard lengths.count + count <= literalCount + distanceCount else { throw .invalidLiteralLengthTree }
        lengths.append(contentsOf: repeatElement(value, count: count))
        reader = next
        return true
    }

    private static func code(
        _ lengths: [UInt8],
        orThrow refusal: IETF.RFC.`1951`.Error
    ) throws(IETF.RFC.`1951`.Error) -> Huffman.Code {
        do throws(Huffman.Error) {
            return try Huffman.Code(Huffman.Lengths(lengths))
        } catch {
            throw refusal
        }
    }
}
