import Byte
import Huffman
import Random
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.DynamicCodes Tests` {
    @Test func `runs of lengths say every length once`() {
        for (value, count) in [(0 as Huffman.Length, 1), (0, 2), (0, 3), (0, 10), (0, 11), (0, 138), (0, 139), (0, 286), (7, 1), (7, 3), (7, 4), (7, 7), (7, 9)] {
            var said = 0
            for run in IETF.RFC.`1951`.LengthRun.runs(of: [Huffman.Length](repeating: value, count: count)) {
                switch run.symbol {
                case 16: said += run.extra + 3
                case 17: said += run.extra + 3
                case 18: said += run.extra + 11
                default: said += 1
                }
            }
            #expect(said == count)
        }
    }

    @Test(arguments: 0..<4)
    func `a block with a code of its own reads back, whatever symbols it holds`(seed: Int) throws {
        var rng = Random.Splitmix64(seed: UInt64(seed) &+ 80)
        for (count, share) in [(1, 0.0), (400, 0), (400, 0.5), (3000, 0.1)] {
            let tokens = Corpus.tokens(count: count, referenceShare: share, using: &rng)
            var literals = [UInt64](repeating: 0, count: 286)
            var distances = [UInt64](repeating: 0, count: 30)
            for token in tokens {
                switch token.value {
                case .literal(let byte): literals[Int(byte.underlying)] += 1

                case .reference(let length, let distance):
                    literals[IETF.RFC.`1951`.encodeLengthCode(length).code] += 1
                    distances[IETF.RFC.`1951`.encodeDistanceCode(distance).code] += 1
                }
            }
            literals[256] = 1
            let codes = try IETF.RFC.`1951`.DynamicCodes(literals: literals, distances: distances)
            var writer = IETF.RFC.`1951`.BitWriter(into: [])
            writer.writeBits(0b101, count: 3)
            codes.write(into: &writer)
            IETF.RFC.`1951`.encode(tokens, codes.literals, codes.distances, into: &writer)
            #expect(try IETF.RFC.`1951`.decompress(writer.finish()) == IETF.RFC.`1951`.decompress(Corpus.fixedStream(tokens)))
        }
    }
}
