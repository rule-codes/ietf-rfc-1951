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
