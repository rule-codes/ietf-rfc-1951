import Byte
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Block Tests` {
    private static func form(_ input: [Byte], level: IETF.RFC.`1951`.Level = .balanced) -> UInt8? {
        IETF.RFC.`1951`.compress(input, level: level).first.map { $0.underlying >> 1 & 3 }
    }

    @Test func `each of the three forms is written where it is the smallest`() {
        #expect(Self.form(Corpus.random(5000)) == 0)
        #expect(Self.form([Byte](utf8: "hello, hello, hello")) == 1)
        #expect(Self.form(Corpus.letters(5000)) == 2)
    }

    @Test(arguments: 0..<6)
    func `the size of a block is what the smallest form takes, to the bit`(seed: Int) {
        for count in [1, 2, 40, 700, 5000] {
            let input =
                switch seed % 3 {
                case 0: Corpus.random(count, seed: UInt64(seed))
                case 1: Corpus.letters(count, seed: UInt64(seed))
                default: Corpus.text(count, seed: UInt64(seed))
                }
            let tokens: [IETF.RFC.`1951`.LZ77Token] = input.map { .literal($0) }
            let block = IETF.RFC.`1951`.Block(tokens, range: 0..<count)
            for phase in 0..<8 {
                func bits(_ write: (inout IETF.RFC.`1951`.BitWriter) -> Void) -> Int {
                    var writer = IETF.RFC.`1951`.BitWriter(into: [])
                    writer.writeBits(0, count: phase)
                    write(&writer)
                    let tail = writer.phase
                    return writer.finish().count * 8 - (8 - tail) % 8 - phase
                }
                let smallest = bits { block.write(input, isFinal: true, into: &$0) }
                #expect(smallest == block.counts.size(phase: phase))
                #expect(smallest <= bits { IETF.RFC.`1951`.encodeFixedHuffmanBlock(tokens: tokens, isFinal: true, into: &$0) })
                #expect(smallest <= bits { IETF.RFC.`1951`.encodeStored(input[...], isFinal: true, into: &$0) })
            }
        }
    }

    @Test func `codes of its own are left out only where they take more bits than the fixed ones`() {
        var rng = Seeded(6)
        var omitted = 0
        for round in 0..<3000 {
            let alphabet = Int.random(in: 1...12, using: &rng)
            let step = Int.random(in: 1...20, using: &rng)
            var literals = [UInt64](repeating: 0, count: 286)
            var distances = [UInt64](repeating: 0, count: 30)
            for _ in 0..<Int.random(in: 1...120, using: &rng) {
                literals[Int.random(in: 0..<alphabet, using: &rng) * step] += 1
                if round % 2 == 0 {
                    literals[Int.random(in: 257...285, using: &rng)] += 1
                    distances[Int.random(in: distances.indices, using: &rng)] += 1
                }
            }
            literals[256] = 1
            let counts = IETF.RFC.`1951`.Counts(literals: literals, distances: distances, bytes: 1 << 20)
            guard counts.codes == nil else { continue }
            omitted += 1
            let codes = IETF.RFC.`1951`.DynamicCodes(literals: literals, distances: distances)
            let own = codes.size + codes.literals.cost(literals) + codes.distances.cost(distances)
            let fixed =
                IETF.RFC.`1951`.fixedLiteralBook.cost(literals) + IETF.RFC.`1951`.fixedDistanceBook.cost(distances)
            #expect(own > fixed)
        }
        #expect(omitted > 100)
    }

    @Test func `stored data over 65,535 bytes takes several blocks`() throws {
        let input = Corpus.random(65_536)
        let stream = IETF.RFC.`1951`.compress(input, level: .none)
        #expect(stream.count == input.count + 10)
        #expect(try IETF.RFC.`1951`.decompress(stream) == input)
    }

    @Test func `letters of an alphabet of 63 take less than 77,000 bytes for 100,000`() throws {
        let input = Corpus.letters(100_000)
        let stream = IETF.RFC.`1951`.compress(input, level: .best)
        #expect(stream.count < 77_000)
        #expect(try IETF.RFC.`1951`.decompress(stream) == input)
    }

    @Test func `on text a higher level is never larger`() {
        let input = Corpus.text(60_000)
        let sizes = [IETF.RFC.`1951`.Level.none, .fast, .balanced, .best].map {
            IETF.RFC.`1951`.compress(input, level: $0).count
        }
        #expect(sizes == sizes.sorted(by: >))
    }
}
