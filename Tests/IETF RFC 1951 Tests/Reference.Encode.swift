import Byte

@testable import IETF_RFC_1951

extension Reference {

    static func encodeFixedHuffmanBlock(
        _ tokens: [IETF.RFC.`1951`.LZ77Token],
        isFinal: Bool,
        into writer: inout BitWriter
    ) {
        writer.writeBit(isFinal ? 1 : 0)
        writer.writeBits(1, count: 2)
        for token in tokens {
            switch token.value {
            case .literal(let byte):
                encodeFixedLiteral(Int(byte.underlying), into: &writer)

            case .reference(let length, let distance):
                let (lengthCode, lengthExtra, lengthExtraBits) = lengthCode(length)
                encodeFixedLiteral(lengthCode, into: &writer)
                writer.writeBits(UInt32(lengthExtra), count: lengthExtraBits)
                let (distCode, distExtra, distExtraBits) = distanceCode(distance)
                writer.writeBitsReversed(UInt32(distCode), count: 5)
                writer.writeBits(UInt32(distExtra), count: distExtraBits)
            }
        }
        encodeFixedLiteral(256, into: &writer)
    }

    private static func encodeFixedLiteral(_ value: Int, into writer: inout BitWriter) {
        if value <= 143 {
            writer.writeBitsReversed(UInt32(0x30 + value), count: 8)
        } else if value <= 255 {
            writer.writeBitsReversed(UInt32(0x190 + (value - 144)), count: 9)
        } else if value <= 279 {
            writer.writeBitsReversed(UInt32(value - 256), count: 7)
        } else if value <= 287 {
            writer.writeBitsReversed(UInt32(0xC0 + (value - 280)), count: 8)
        }
    }

    static func lengthCode(_ length: Int) -> (code: Int, extra: Int, extraBits: Int) {
        let bases = IETF.RFC.`1951`.lengthBase
        for (i, base) in bases.enumerated() {
            let nextBase = bases.indices.contains(i + 1) ? bases[i + 1] : 259
            if length >= base && length < nextBase {
                return (257 + i, length - base, IETF.RFC.`1951`.lengthExtraBits[i])
            }
        }
        return (285, 0, 0)
    }

    static func distanceCode(_ distance: Int) -> (code: Int, extra: Int, extraBits: Int) {
        let bases = IETF.RFC.`1951`.distanceBase
        for (i, base) in bases.enumerated() {
            let nextBase = bases.indices.contains(i + 1) ? bases[i + 1] : 32769
            if distance >= base && distance < nextBase {
                return (i, distance - base, IETF.RFC.`1951`.distanceExtraBits[i])
            }
        }
        return (29, distance - bases[29], IETF.RFC.`1951`.distanceExtraBits[29])
    }
}
