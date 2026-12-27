internal import Byte

extension IETF.RFC.`1951` {

    static func encodeStored(
        _ data: ArraySlice<Byte>,
        isFinal: Bool,
        into writer: inout BitWriter
    ) {
        var rest = data
        repeat {
            let piece = rest.prefix(maxStoredBlockSize)
            rest = rest.dropFirst(piece.count)
            writer.writeBit(isFinal && rest.isEmpty ? 1 : 0)
            writer.writeBits(0, count: 2)
            writer.writeUInt16LE(UInt16(truncatingIfNeeded: piece.count))
            writer.writeUInt16LE(~UInt16(truncatingIfNeeded: piece.count))
            writer.writeBytes(piece)
        } while !rest.isEmpty
    }

    static func encodeFixedHuffmanBlock(
        tokens: [LZ77Token],
        isFinal: Bool,
        into writer: inout BitWriter
    ) {
        writer.writeBit(isFinal ? 1 : 0)
        writer.writeBits(1, count: 2)
        encode(tokens, fixedLiteralBook, fixedDistanceBook, into: &writer)
    }

    static func encode(
        _ tokens: [LZ77Token],
        _ literals: Codebook,
        _ distances: Codebook,
        into writer: inout BitWriter
    ) {
        literals.words.withUnsafeBufferPointer { literals in
            distances.words.withUnsafeBufferPointer { distances in
                for token in tokens {
                    switch token.value {
                    case .literal(let byte):
                        writer.writeCode(unsafe literals[Int(byte.underlying)])

                    case .reference(let length, let distance):
                        let (lengthCode, lengthExtra, lengthExtraBits) = encodeLengthCode(length)
                        writer.writeCode(unsafe literals[lengthCode])
                        writer.writeBits(UInt32(truncatingIfNeeded: lengthExtra), count: lengthExtraBits)
                        let (distanceCode, distanceExtra, distanceExtraBits) = encodeDistanceCode(distance)
                        writer.writeCode(unsafe distances[distanceCode])
                        writer.writeBits(UInt32(truncatingIfNeeded: distanceExtra), count: distanceExtraBits)
                    }
                }
                writer.writeCode(unsafe literals[256])
            }
        }
    }
}

extension IETF.RFC.`1951`.BitWriter {

    @inline(__always)
    mutating func writeCode(_ word: UInt32) {
        writeBits(word & 0xFFFF, count: Int(word &>> 16))
    }
}
