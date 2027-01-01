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
        private var runLengths: [Huffman.Length] = []
        private var runTable: Huffman.Table?
        private var lengths: [Huffman.Length] = []
        private var runRoom: IETF.RFC.`1951`.Trees.Room
        private var literalRoom: IETF.RFC.`1951`.Trees.Room
        private var distanceRoom: IETF.RFC.`1951`.Trees.Room

        init?(from reader: inout IETF.RFC.`1951`.BitReader) throws(IETF.RFC.`1951`.Error) {
            reader.refill()
            guard reader.known(5) <= 286 - 257 else { throw .invalidLiteralLengthTree }
            guard let counts = reader.take(14) else { return nil }
            literalCount = Int(counts & 31) + 257
            distanceCount = Int(counts >> 5 & 31) + 1
            runCount = Int(counts >> 10) + 4
            runRoom = IETF.RFC.`1951`.Trees.Room(unread: runCount)
            literalRoom = IETF.RFC.`1951`.Trees.Room(unread: literalCount)
            distanceRoom = IETF.RFC.`1951`.Trees.Room(unread: distanceCount)
        }
    }
}

extension IETF.RFC.`1951`.Trees.Reading {

    private var total: Int { literalCount &+ distanceCount }

    mutating func trees(
        from reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> IETF.RFC.`1951`.Trees? {
        guard let table = try runTable(from: &reader) else { return nil }
        lengths.reserveCapacity(total)
        while lengths.count < total {
            guard try readRun(table, from: &reader) else { return nil }
        }
        return IETF.RFC.`1951`.Trees(
            literalLength: IETF.RFC.`1951`.HuffmanTree(
                try Self.code(Array(lengths.prefix(literalCount)), orThrow: .invalidLiteralLengthTree),
                payload: IETF.RFC.`1951`.literalLengthPayload
            ),
            distance: IETF.RFC.`1951`.HuffmanTree(
                try Self.code(Array(lengths.dropFirst(literalCount)), orThrow: .invalidDistanceTree),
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
            runLengths.append(Huffman.Length(clamping: length))
            runRoom.take(Huffman.Length(clamping: length))
            guard runRoom.canBeFilled else { throw .invalidCodeLengthCodes }
        }
        var ordered = [Huffman.Length](repeating: 0, count: IETF.RFC.`1951`.codeLengthOrder.count)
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
        guard let match = table[UInt32(truncatingIfNeeded: reader.buffer)] else { throw .invalidHuffmanCode }
        var next = reader
        guard next.take(Int(match.length)) != nil else { return false }
        let value: Huffman.Length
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
            (value, base, extraBits) = (Huffman.Length(clamping: match.symbol), 1, 0)
        }
        var count = base &+ Int(next.known(extraBits))
        guard lengths.count &+ count <= total else { throw .invalidLiteralLengthTree }
        guard next.take(extraBits) != nil else { return false }
        while count > 0 {
            try append(value)
            count &-= 1
        }
        reader = next
        return true
    }

    private mutating func append(_ length: Huffman.Length) throws(IETF.RFC.`1951`.Error) {
        lengths.append(length)
        if lengths.count <= literalCount {
            literalRoom.take(length)
            guard lengths.count <= 256 || lengths[256] > 0, literalRoom.canBeFilled || literalRoom.isOneBit else {
                throw .invalidLiteralLengthTree
            }
        } else {
            distanceRoom.take(length)
            guard distanceRoom.canBeFilled || distanceRoom.isOneBit || distanceRoom.isUnused else {
                throw .invalidDistanceTree
            }
        }
    }

    private static func code(
        _ lengths: [Huffman.Length],
        orThrow refusal: IETF.RFC.`1951`.Error
    ) throws(IETF.RFC.`1951`.Error) -> Huffman.Code {
        do throws(Huffman.Error) {
            return try Huffman.Code(Huffman.Lengths(lengths))
        } catch {
            throw refusal
        }
    }
}
