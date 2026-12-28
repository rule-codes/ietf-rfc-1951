import Byte
import Random
import Testing

@testable import IETF_RFC_1951

enum `Deflate Equivalence Tests` {}

extension `Deflate Equivalence Tests` {
    @Suite
    struct `The word-at-a-time deflate writes what the plain bit-by-bit deflate writes` {

        @Test
        func `length and distance codes match the linear search for every value`() {
            for length in (0...300) {
                #expect(IETF.RFC.`1951`.encodeLengthCode(length) == Reference.lengthCode(length))
            }
            for distance in (-2...33_000) {
                #expect(IETF.RFC.`1951`.encodeDistanceCode(distance) == Reference.distanceCode(distance))
            }
        }

        @Test(arguments: 0..<4)
        func `the bit writer writes what the plain bit writer writes`(seed: Int) {
            var rng = Random.Splitmix64(seed: UInt64(seed) &+ 40)
            for _ in 0..<200 {
                var fast = IETF.RFC.`1951`.BitWriter(into: [])
                var plain = Reference.BitWriter()
                for _ in 0..<Int.random(in: 0...300, using: &rng) {
                    let value = UInt32.random(in: 0...UInt32.max, using: &rng)
                    let count = Int.random(in: 0...16, using: &rng)
                    switch Int.random(in: 0...9, using: &rng) {
                    case 0:
                        fast.writeBit(UInt8(value & 1))
                        plain.writeBit(UInt8(value & 1))

                    case 1...7:
                        fast.writeBits(value, count: count)
                        plain.writeBits(value, count: count)

                    case 8:
                        fast.alignToByte()
                        plain.alignToByte()

                    default:
                        let bytes = (0..<count).map { _ in Byte(UInt8.random(in: 0...255, using: &rng)) }
                        fast.writeBytes(bytes)
                        plain.writeBytes(bytes)
                    }
                }
                #expect(fast.finish() == plain.finish())
            }
        }

        @Test
        func `compress into a buffer keeps its bytes and appends the stream`() {
            let input = Corpus.text(5000)
            var output: [Byte] = [Byte(9), Byte(8)]
            IETF.RFC.`1951`.compress(input, into: &output)
            #expect(output == [Byte(9), Byte(8)] + IETF.RFC.`1951`.compress(input))
        }
    }
}
