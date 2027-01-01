import Byte
import Huffman

@testable import IETF_RFC_1951

enum Reference {}

extension Reference {

    static func decompress(_ input: [Byte], into output: inout [Byte]) throws(IETF.RFC.`1951`.Error) {
        guard !input.isEmpty else {
            throw .empty
        }
        var reader = BitReader(input)
        let origin = output.count
        var isFinal = false
        while !isFinal {
            isFinal = try decodeBlock(from: &reader, into: &output, origin: origin)
        }
    }

    private static func decodeBlock(
        from reader: inout BitReader,
        into output: inout [Byte],
        origin: Int
    ) throws(IETF.RFC.`1951`.Error) -> Bool {
        let isFinal = try reader.readBit() == 1
        let btype = try reader.readBits(2)
        switch btype {
        case 0:
            reader.alignToByte()
            let len = try reader.readUInt16LE()
            for shift in [0, 8] as [UInt16] {
                guard try reader.readBytes(1)[0].underlying == UInt8(truncatingIfNeeded: ~len >> shift) else {
                    throw .invalidStoredBlockLength
                }
            }
            for _ in 0..<len {
                output.append(contentsOf: try reader.readBytes(1))
            }

        case 1:
            try decodeHuffmanBlock(
                from: &reader,
                literalTree: try Tree(lengths: IETF.RFC.`1951`.fixedLiteralLengths.map { Int($0.bits) }, refusal: .invalidLiteralLengthTree),
                distanceTree: try Tree(lengths: [Int](repeating: 5, count: 32), refusal: .invalidDistanceTree),
                into: &output,
                origin: origin
            )

        case 2:
            let (literalTree, distanceTree) = try readDynamicTrees(from: &reader)
            try decodeHuffmanBlock(
                from: &reader,
                literalTree: literalTree,
                distanceTree: distanceTree,
                into: &output,
                origin: origin
            )

        default:
            throw .invalidBlockType(Byte(UInt8(btype)))
        }
        return isFinal
    }

    private static func decodeHuffmanBlock(
        from reader: inout BitReader,
        literalTree: Tree,
        distanceTree: Tree,
        into output: inout [Byte],
        origin: Int
    ) throws(IETF.RFC.`1951`.Error) {
        while true {
            let symbol = try literalTree.decode(from: &reader)
            if symbol < 256 {
                output.append(Byte(UInt8(symbol)))
            } else if symbol == 256 {
                return
            } else {
                let index = symbol - 257
                guard index < IETF.RFC.`1951`.lengthBase.count else {
                    throw .invalidLengthCode(symbol)
                }
                guard output.count > origin else { throw .distanceTooFar }
                guard !distanceTree.isEmpty else { throw .invalidHuffmanCode }
                let length =
                    IETF.RFC.`1951`.lengthBase[index]
                    + Int(try reader.readBits(IETF.RFC.`1951`.lengthExtraBits[index]))
                let code = try distanceTree.decode(from: &reader)
                guard code < IETF.RFC.`1951`.distanceBase.count else {
                    throw .invalidDistanceCode(code)
                }
                let distance = try reader.readNumber(
                    from: IETF.RFC.`1951`.distanceBase[code],
                    extraBits: IETF.RFC.`1951`.distanceExtraBits[code],
                    atMost: output.count - origin,
                    orThrow: .distanceTooFar
                )
                let start = output.count - distance
                for i in (0..<length) {
                    output.append(output[start + i % distance])
                }
            }
        }
    }

    private static func readDynamicTrees(
        from reader: inout BitReader
    ) throws(IETF.RFC.`1951`.Error) -> (Tree, Tree) {
        let hlit = Int(try reader.readBits(5)) + 257
        guard hlit <= 286 else { throw .invalidLiteralLengthTree }
        let hdist = Int(try reader.readBits(5)) + 1
        let hclen = Int(try reader.readBits(4)) + 4

        var codeLengthLengths = [Int](repeating: 0, count: 19)
        for i in 0..<hclen {
            codeLengthLengths[IETF.RFC.`1951`.codeLengthOrder[i]] = Int(try reader.readBits(3))
            guard canBeCompleted(codeLengthLengths, unread: hclen - 1 - i) else { throw .invalidCodeLengthCodes }
        }
        let codeLengthTree = try Tree(lengths: codeLengthLengths, refusal: .invalidCodeLengthCodes)

        var all = [Int]()
        while all.count < hlit + hdist {
            let symbol = try codeLengthTree.decode(from: &reader)
            if symbol == 16, all.isEmpty { throw .invalidLiteralLengthTree }
            let (value, base, extraBits) =
                switch symbol {
                case 16: (all.last ?? 0, 3, 2)
                case 17: (0, 3, 3)
                case 18: (0, 11, 7)
                default: (symbol, 1, 0)
                }
            let count = try reader.readNumber(
                from: base,
                extraBits: extraBits,
                atMost: hlit + hdist - all.count,
                orThrow: .invalidLiteralLengthTree
            )
            for _ in 0..<count {
                all.append(value)
                try check(all, literalCount: hlit, distanceCount: hdist)
            }
        }

        let literal = Array(all.prefix(hlit))
        let distance = Array(all.dropFirst(hlit).prefix(hdist))
        return (
            try Tree(lengths: literal, refusal: .invalidLiteralLengthTree),
            try Tree(lengths: distance, refusal: .invalidDistanceTree)
        )
    }

    private static func check(
        _ lengths: [Int],
        literalCount: Int,
        distanceCount: Int
    ) throws(IETF.RFC.`1951`.Error) {
        let isLiteral = lengths.count <= literalCount
        let code = isLiteral ? lengths[...] : lengths[literalCount...]
        let unread = (isLiteral ? literalCount : distanceCount) - code.count
        let used = code.filter { $0 > 0 }
        let isOneBit = unread == 0 && used == [1]
        let isUnused = !isLiteral && unread == 0 && used.isEmpty
        let endsBlocks = lengths.count <= 256 || lengths[256] > 0
        guard endsBlocks, isOneBit || isUnused || canBeCompleted(used, unread: unread) else {
            throw isLiteral ? .invalidLiteralLengthTree : .invalidDistanceTree
        }
    }

    private static func canBeCompleted(_ lengths: [Int], unread: Int) -> Bool {
        var free = 1 << 15
        for length in lengths where length > 0 { free -= 1 << (15 - length) }
        guard free >= 0 else { return false }
        var needed = 0
        while free > 0 {
            needed += free % 2
            free /= 2
        }
        return needed <= unread
    }
}
