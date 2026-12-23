internal import Bit_Pattern
internal import Huffman

extension IETF.RFC.`1951` {

    static let codeLengthOrder: [Int] = [
        16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15,
    ]

    static func readDynamicTrees(
        from reader: inout BitReader
    ) throws(Error) -> (literalLength: HuffmanTree, distance: HuffmanTree) {

        let hlit = Int(try reader.readBits(5)) + 257
        let hdist = Int(try reader.readBits(5)) + 1
        let hclen = Int(try reader.readBits(4)) + 4

        var codeLengthLengths = [UInt8](repeating: 0, count: 19)
        for i in 0..<hclen {
            codeLengthLengths[codeLengthOrder[i]] = UInt8(try reader.readBits(3))
        }

        let codeLengthTable = Huffman.Table(
            try code(codeLengthLengths, orThrow: .invalidCodeLengthCodes),
            order: .lsb
        )

        var allLengths = [UInt8]()
        allLengths.reserveCapacity(hlit + hdist + 138)

        while allLengths.count < hlit + hdist {
            reader.refill()
            guard let match = codeLengthTable[UInt32(truncatingIfNeeded: reader.buffer)],
                match.length <= reader.available
            else {
                throw .invalidHuffmanCode
            }
            reader.consume(Int(match.length))
            let symbol = match.symbol

            if symbol < 16 {

                allLengths.append(UInt8(symbol))
            } else if symbol == 16 {

                guard let last = allLengths.last else {
                    throw .invalidLiteralLengthTree
                }
                let repeatCount = Int(try reader.readBits(2)) + 3
                allLengths.append(contentsOf: repeatElement(last, count: repeatCount))
            } else if symbol == 17 {

                let repeatCount = Int(try reader.readBits(3)) + 3
                allLengths.append(contentsOf: repeatElement(0, count: repeatCount))
            } else if symbol == 18 {

                let repeatCount = Int(try reader.readBits(7)) + 11
                allLengths.append(contentsOf: repeatElement(0, count: repeatCount))
            }
        }

        let distanceLengths = Array(allLengths.dropFirst(hlit).prefix(hdist))
        let hasDistances = distanceLengths.contains { $0 > 0 }

        return (
            HuffmanTree(
                try code(Array(allLengths.prefix(hlit)), orThrow: .invalidLiteralLengthTree),
                payload: literalLengthPayload
            ),
            HuffmanTree(
                try code(hasDistances ? distanceLengths : [1], orThrow: .invalidDistanceTree),
                payload: distancePayload
            )
        )
    }

    private static func code(_ lengths: [UInt8], orThrow refusal: IETF.RFC.`1951`.Error) throws(Error) -> Huffman.Code {
        do throws(Huffman.Error) {
            return try Huffman.Code(Huffman.Lengths(lengths))
        } catch {
            throw refusal
        }
    }
}
