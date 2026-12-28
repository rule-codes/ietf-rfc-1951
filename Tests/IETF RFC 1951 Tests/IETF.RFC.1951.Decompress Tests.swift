import Byte
import Random
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Decompress Tests` {
    @Test(arguments: IETF.RFC.`1951`.Level.allCases)
    func `decompress says where the stream ended`(level: IETF.RFC.`1951`.Level) throws {
        for input in [Corpus.text(3000), Corpus.random(300), [Byte(1)], []] {
            let stream = IETF.RFC.`1951`.compress(input, level: level)
            for extra in [0, 1, 7, 8, 9, 40] {
                var output: [Byte] = []
                let end = try IETF.RFC.`1951`.decompress(stream + [Byte](repeating: Byte(0xFF), count: extra), into: &output)
                #expect(end == stream.count)
                #expect(output == input)
            }
        }
    }

    @Test func `streams one after the other are read by their ends`() throws {
        let inputs = [Corpus.text(500), Corpus.letters(700), Corpus.random(90)]
        let joined = [Byte(9)] + inputs.flatMap { IETF.RFC.`1951`.compress($0) }
        var rest = joined.dropFirst()
        var outputs: [[Byte]] = []
        while !rest.isEmpty {
            var output: [Byte] = []
            rest = rest[try IETF.RFC.`1951`.decompress(rest, into: &output)...]
            outputs.append(output)
        }
        #expect(outputs == inputs)
    }

    @Test func `a run of code lengths that passes the last one is refused`() {
        var writer = Reference.BitWriter()
        writer.writeBit(1)
        writer.writeBits(2, count: 2)
        writer.writeBits(0, count: 5)
        writer.writeBits(0, count: 5)
        writer.writeBits(0, count: 4)
        for length in [0, 0, 1, 1] as [UInt32] { writer.writeBits(length, count: 3) }
        for extra in [127, 127] as [UInt32] {
            writer.writeBit(1)
            writer.writeBits(extra, count: 7)
        }
        #expect(throws: IETF.RFC.`1951`.Error.invalidLiteralLengthTree) {
            try IETF.RFC.`1951`.decompress(writer.finish())
        }
    }

    @Test func `code lengths that ask for more words than there are are refused`() {
        func stream(_ literal: [Int], _ distance: [Int], runs: [Int]? = nil) -> [Byte] {
            var rng = Random.Splitmix64(seed: 1)
            var writer = Reference.BitWriter()
            Corpus.writeDynamicHeader(
                literalLengths: literal,
                distanceLengths: distance,
                codeLengthLengths: runs ?? Corpus.completeLengths(count: 19, maxLength: 7, using: &rng),
                useRuns: false,
                isFinal: true,
                into: &writer
            )
            return writer.finish()
        }
        let good = [Int](repeating: 8, count: 255) + [9, 9]
        #expect(throws: IETF.RFC.`1951`.Error.invalidLiteralLengthTree) {
            try IETF.RFC.`1951`.decompress(stream([1, 1, 1] + good.dropFirst(3), [1]))
        }
        #expect(throws: IETF.RFC.`1951`.Error.invalidDistanceTree) {
            try IETF.RFC.`1951`.decompress(stream(good, [1, 1, 1]))
        }
        #expect(throws: IETF.RFC.`1951`.Error.invalidCodeLengthCodes) {
            try IETF.RFC.`1951`.decompress(stream(good, [1], runs: [Int](repeating: 1, count: 19)))
        }
    }
}
