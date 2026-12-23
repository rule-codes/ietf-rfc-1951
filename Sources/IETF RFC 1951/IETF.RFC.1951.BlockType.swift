internal import Byte

extension IETF.RFC.`1951` {

    enum BlockType: UInt8 {

        case stored = 0

        case fixedHuffman = 1

        case dynamicHuffman = 2

        case reserved = 3
    }

    static let maxStoredBlockSize = 65535
}

extension IETF.RFC.`1951` {

    static func decodeBlock(
        from reader: inout BitReader,
        into inflated: inout Inflated
    ) throws(Error) -> Bool {

        let isFinal = try reader.readBit() == 1
        let btype = try reader.readBits(2)

        guard let blockType = BlockType(rawValue: UInt8(btype)) else {
            throw .invalidBlockType(Byte(UInt8(btype)))
        }

        switch blockType {
        case .stored:
            try decodeStoredBlock(from: &reader, into: &inflated)

        case .fixedHuffman:
            try decodeHuffmanBlock(
                from: &reader,
                literalTree: fixedLiteralLengthTree,
                distanceTree: fixedDistanceTree,
                into: &inflated
            )

        case .dynamicHuffman:
            let (literalTree, distanceTree) = try readDynamicTrees(from: &reader)
            try decodeHuffmanBlock(
                from: &reader,
                literalTree: literalTree,
                distanceTree: distanceTree,
                into: &inflated
            )

        case .reserved:
            throw .invalidBlockType(Byte(3))
        }

        return isFinal
    }

    private static func decodeStoredBlock(
        from reader: inout BitReader,
        into inflated: inout Inflated
    ) throws(Error) {

        reader.alignToByte()

        let len = try reader.readUInt16LE()
        let nlen = try reader.readUInt16LE()

        guard len == ~nlen else {
            throw .invalidStoredBlockLength
        }

        try reader.readBytes(Int(len), into: &inflated)
    }

    private static func decodeHuffmanBlock(
        from reader: inout BitReader,
        literalTree: borrowing HuffmanTree,
        distanceTree: borrowing HuffmanTree,
        into inflated: inout Inflated
    ) throws(Error) {
        try literalTree.table.withUnsafeBufferPointer { literal throws(Error) in
            try distanceTree.table.withUnsafeBufferPointer { distance throws(Error) in
                try unsafe decodeSymbols(
                    from: &reader,
                    into: &inflated,
                    literal: literal,
                    distance: distance
                )
            }
        }
    }

    private static func decodeSymbols(
        from reader: inout BitReader,
        into inflated: inout Inflated,
        literal: UnsafeBufferPointer<UInt32>,
        distance: UnsafeBufferPointer<UInt32>
    ) throws(Error) {
        var bits = reader
        var out = inflated
        defer {
            reader = bits
            inflated = out
        }
        while true {
            out.reserve(Inflated.slack)
            if bits.available < 15 {
                bits.refill()
            }
            let entry = try unsafe HuffmanTree.decode(literal, from: &bits)

            switch entry >> kindShift {
            case kindLiteral:
                out.append(UInt8(truncatingIfNeeded: entry))

            case kindEnd:
                return

            case kindLengthOrDistance:
                bits.refill()
                let length = Int(entry & 0xFFFF) &+ Int(try bits.take(Int((entry >> extraShift) & 15)))
                let distanceEntry = try unsafe HuffmanTree.decode(distance, from: &bits)
                guard distanceEntry >> kindShift == kindLengthOrDistance else {
                    throw .invalidDistanceCode(Int(distanceEntry & 0xFFFF))
                }
                let distance =
                    Int(distanceEntry & 0xFFFF)
                    &+ Int(try bits.take(Int((distanceEntry >> extraShift) & 15)))
                guard distance <= out.count else {
                    throw .distanceTooFar
                }
                guard distance <= out.reach else {
                    throw .distanceBeyondWindow
                }
                out.copy(distance: distance, length: length)

            default:
                throw .invalidLengthCode(Int(entry & 0xFFFF))
            }
        }
    }
}
