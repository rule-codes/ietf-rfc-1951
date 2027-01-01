extension IETF.RFC.`1951` {

    struct Trees {

        let literalLength: HuffmanTree
        let distance: HuffmanTree
    }
}

extension IETF.RFC.`1951`.Trees {

    static var fixed: Self {
        Self(literalLength: IETF.RFC.`1951`.fixedLiteralLengthTree, distance: IETF.RFC.`1951`.fixedDistanceTree)
    }

    func decode(
        from reader: inout IETF.RFC.`1951`.BitReader,
        into inflated: inout IETF.RFC.`1951`.Inflated.Tail
    ) throws(IETF.RFC.`1951`.Error) -> Pause {
        try literalLength.table.withUnsafeBufferPointer { literal throws(IETF.RFC.`1951`.Error) in
            try distance.table.withUnsafeBufferPointer { distance throws(IETF.RFC.`1951`.Error) in
                try unsafe Self.decode(from: &reader, into: &inflated, literal: literal, distance: distance)
            }
        }
    }

    private static func decode(
        from reader: inout IETF.RFC.`1951`.BitReader,
        into inflated: inout IETF.RFC.`1951`.Inflated.Tail,
        literal: UnsafeBufferPointer<UInt32>,
        distance: UnsafeBufferPointer<UInt32>
    ) throws(IETF.RFC.`1951`.Error) -> Pause {
        typealias RFC = IETF.RFC.`1951`
        var bits = reader
        var out = inflated
        defer {
            reader = bits
            inflated = out
        }
        while out.room > 0 {
            if bits.available < 15 {
                bits.refill()
            }
            let start = bits
            guard let entry = try unsafe RFC.HuffmanTree.decode(literal, from: &bits) else { return .endOfInput }

            switch entry >> RFC.kindShift {
            case RFC.kindLiteral:
                out.append(UInt8(truncatingIfNeeded: entry))

            case RFC.kindEnd:
                return .endOfBlock

            case RFC.kindLengthOrDistance:
                guard out.count > 0 else { throw .distanceTooFar }
                bits.refill()
                guard let lengthExtra = bits.take(Int((entry >> RFC.extraShift) & 15)),
                    let distanceEntry = try unsafe RFC.HuffmanTree.decode(distance, from: &bits)
                else {
                    guard unsafe distance[0] != 0 else { throw .invalidHuffmanCode }
                    bits = start
                    bits.refill()
                    return .endOfInput
                }
                guard distanceEntry >> RFC.kindShift == RFC.kindLengthOrDistance else {
                    throw .invalidDistanceCode(Int(distanceEntry & 0xFFFF))
                }
                let extraBits = Int((distanceEntry >> RFC.extraShift) & 15)
                guard let distanceExtra = bits.take(extraBits) else {
                    guard Int(distanceEntry & 0xFFFF) &+ Int(bits.known(extraBits)) <= out.count else {
                        throw .distanceTooFar
                    }
                    bits = start
                    bits.refill()
                    return .endOfInput
                }
                let distance = Int(distanceEntry & 0xFFFF) &+ Int(distanceExtra)
                guard distance <= out.count else {
                    throw .distanceTooFar
                }
                guard distance <= out.reach else {
                    throw .distanceBeyondWindow
                }
                out.copy(distance: distance, length: Int(entry & 0xFFFF) &+ Int(lengthExtra))

            default:
                throw .invalidLengthCode(Int(entry & 0xFFFF))
            }
        }
        guard out.room == 0 else { return .noRoom }
        bits.refill()
        var next = bits
        guard let entry = try unsafe RFC.HuffmanTree.decode(literal, from: &next),
            entry >> RFC.kindShift == RFC.kindEnd
        else { return .noRoom }
        bits = next
        return .endOfBlock
    }
}
