import Byte
import Random
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Decompressor Tests` {
    private static var streams: [(stream: [Byte], input: [Byte])] {
        let input = Corpus.text(500)
        var rng = Random.Splitmix64(seed: 70)
        let tokens = Corpus.tokens(count: 60, referenceShare: 0.4, using: &rng)
        var writer = Reference.BitWriter()
        Corpus.dynamicBlock(
            tokens,
            literalLengths: Corpus.completeLengths(count: 286, maxLength: 15, using: &rng),
            distanceLengths: Corpus.completeLengths(count: 30, maxLength: 15, using: &rng),
            codeLengthLengths: Corpus.completeLengths(count: 19, maxLength: 7, using: &rng),
            useRuns: true,
            isFinal: true,
            into: &writer
        )
        let dynamic = writer.finish()
        var expected: [Byte] = []
        do throws(IETF.RFC.`1951`.Error) {
            try Reference.decompress(dynamic, into: &expected)
        } catch {
            Issue.record("The reference refuses the stream: \(error)")
        }
        return IETF.RFC.`1951`.Level.allCases.map { (IETF.RFC.`1951`.compress(input, level: $0), input) } + [(dynamic, expected)]
    }

    @Test func `every split into two pieces gives the bytes of the whole`() throws {
        for (stream, input) in Self.streams {
            for split in 0...stream.count {
                #expect(try Corpus.inflated([stream[..<split], stream[split...]]) == input)
            }
        }
    }

    @Test func `pieces of one byte give the bytes of the whole`() throws {
        for (stream, input) in Self.streams {
            #expect(try Corpus.inflated(stream.indices.map { stream[$0...$0] }) == input)
        }
    }

    @Test(arguments: IETF.RFC.`1951`.Level.allCases)
    func `seeded splits of larger streams give the bytes of the whole`(level: IETF.RFC.`1951`.Level) throws {
        var rng = Random.Splitmix64(seed: 71)
        for input in [Corpus.text(300_000), Corpus.runs(700_000), Corpus.random(300_000)] {
            let stream = IETF.RFC.`1951`.compress(input, level: level)
            for largest in [40, 5000, 200_000] {
                #expect(try Corpus.inflated(Corpus.pieces(of: stream, upTo: largest, using: &rng)) == input)
            }
        }
    }

    @Test func `it says that the stream ended and how much of the last piece it used`() throws {
        for (stream, input) in Self.streams {
            let more = stream + [Byte](repeating: Byte(0xFF), count: 20)
            for split in 0..<stream.count {
                var decompressor = IETF.RFC.`1951`.Decompressor()
                var output: [Byte] = []
                #expect(try decompressor.update(more[..<split], into: &output) == split)
                #expect(!decompressor.isFinished)
                #expect(try decompressor.update(more[split...], into: &output) == stream.count)
                #expect(decompressor.isFinished)
                #expect(try decompressor.update(more, into: &output) == 0)
                #expect(output == input)
            }
        }
    }

    @Test func `a stream cut short is an error only at the end`() throws {
        for (stream, input) in Self.streams {
            for count in 0..<stream.count {
                var decompressor = IETF.RFC.`1951`.Decompressor()
                var output: [Byte] = []
                try decompressor.update(stream.prefix(count), into: &output)
                #expect(input.starts(with: output))
                #expect(throws: IETF.RFC.`1951`.Error.unexpectedEndOfInput) { try decompressor.finish() }
            }
        }
    }

    @Test func `after an error every call gives that error`() {
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        for _ in 0..<2 {
            #expect(throws: IETF.RFC.`1951`.Error.invalidBlockType(Byte(3))) {
                try decompressor.update([Byte(7)], into: &output)
            }
        }
        #expect(throws: IETF.RFC.`1951`.Error.invalidBlockType(Byte(3))) { try decompressor.finish() }
        #expect(output.isEmpty)
    }

    @Test func `corrupted streams give in pieces what they give whole`() {
        func result(_ pieces: [ArraySlice<Byte>]) -> (output: [Byte], error: IETF.RFC.`1951`.Error?) {
            var decompressor = IETF.RFC.`1951`.Decompressor()
            var output: [Byte] = []
            do throws(IETF.RFC.`1951`.Error) {
                for piece in pieces { try decompressor.update(piece, into: &output) }
                try decompressor.finish()
            } catch {
                return (output, error)
            }
            return (output, nil)
        }
        var rng = Random.Splitmix64(seed: 72)
        for (source, _) in Self.streams {
            for _ in 0..<100 {
                var stream = source
                let index = Int.random(in: stream.indices, using: &rng)
                stream[index] = Byte(stream[index].underlying ^ (1 << UInt8.random(in: 0...7, using: &rng)))
                let whole = result([stream[...]])
                let split = result(Corpus.pieces(of: stream, upTo: 9, using: &rng))
                #expect(split.output == whole.output)
                #expect(split.error == whole.error)
            }
        }
    }

    @Test func `a small piece gives a bounded output, so a caller can stop a stream that grows`() throws {
        let stream = IETF.RFC.`1951`.compress([Byte](repeating: Byte(0), count: 4 << 20))
        var decompressor = IETF.RFC.`1951`.Decompressor()
        for start in stride(from: 0, to: stream.count, by: 64) {
            var output: [Byte] = []
            try decompressor.update(stream[start...].prefix(64), into: &output)
            #expect(output.count <= 1032 * 64 + 1032)
        }
        try decompressor.finish()
    }
}

extension `IETF.RFC.1951.Decompressor Tests` {
    private static func drained(
        _ pieces: [ArraySlice<Byte>],
        maximum: Cardinal
    ) throws(IETF.RFC.`1951`.Error) -> [Byte] {
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        for var piece in pieces {
            repeat {
                var handed: [Byte] = []
                piece = piece[try decompressor.update(piece, into: &handed, maximum: maximum)...]
                #expect(handed.count <= Int(clamping: maximum))
                output += handed
            } while decompressor.status == .outputWaiting
            #expect(piece.isEmpty)
        }
        #expect(decompressor.status == .finished)
        try decompressor.finish()
        return output
    }

    @Test(arguments: IETF.RFC.`1951`.Level.allCases, [1, 3, 64] as [Cardinal])
    func `a stream cut at every byte gives the same bytes under a bound`(
        level: IETF.RFC.`1951`.Level,
        maximum: Cardinal
    ) throws {
        for input in [Corpus.text(300), Corpus.runs(700), Corpus.random(100)] {
            let stream = IETF.RFC.`1951`.compress(input, level: level)
            for split in 0...stream.count {
                #expect(try Self.drained([stream[..<split], stream[split...]], maximum: maximum) == input)
            }
        }
    }

    @Test(arguments: IETF.RFC.`1951`.Level.allCases, [1000, 40_000, 200_000] as [Cardinal])
    func `larger streams in seeded pieces give the same bytes under a bound`(
        level: IETF.RFC.`1951`.Level,
        maximum: Cardinal
    ) throws {
        var rng = Random.Splitmix64(seed: 73)
        for input in [Corpus.text(300_000), Corpus.runs(700_000), Corpus.random(300_000)] {
            let stream = IETF.RFC.`1951`.compress(input, level: level)
            for largest in [40, 5000, 200_000] {
                let pieces = Corpus.pieces(of: stream, upTo: largest, using: &rng)
                #expect(try Self.drained(pieces, maximum: maximum) == input)
            }
        }
    }

    @Test(arguments: [1, 1000, 40_000, 200_000] as [Cardinal])
    func `an update gives all of its bound while more output waits`(maximum: Cardinal) throws {
        for input in [Corpus.text(300_000), [Byte](repeating: Byte(0), count: 1 << 20)] {
            let stream = IETF.RFC.`1951`.compress(input)
            var decompressor = IETF.RFC.`1951`.Decompressor()
            var rest = stream[...]
            for _ in 0..<5 {
                var handed: [Byte] = []
                rest = rest[try decompressor.update(rest, into: &handed, maximum: maximum)...]
                guard decompressor.status == .outputWaiting else { break }
                #expect(handed.count == Int(clamping: maximum))
            }
        }
    }

    @Test func `bytes after the end are left over, also behind waiting output`() throws {
        let input = Corpus.text(5_000)
        let stream = IETF.RFC.`1951`.compress(input)
        let more = stream + [Byte](repeating: Byte(0xFF), count: 20)
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        var rest = more[...]
        repeat {
            rest = rest[try decompressor.update(rest, into: &output, maximum: 7)...]
        } while decompressor.status == .outputWaiting
        #expect(decompressor.status == .finished)
        #expect(rest.startIndex == stream.count)
        #expect(output == input)
    }

    @Test(arguments: IETF.RFC.`1951`.Level.allCases)
    func `output that fits the bound exactly leaves nothing waiting`(level: IETF.RFC.`1951`.Level) throws {
        for input in [Corpus.text(300), Corpus.runs(700), Corpus.random(100), Corpus.text(100_000)] {
            let stream = IETF.RFC.`1951`.compress(input, level: level)
            var decompressor = IETF.RFC.`1951`.Decompressor()
            var output: [Byte] = []
            let end = try decompressor.update(stream, into: &output, maximum: Cardinal(UInt(input.count)))
            #expect(decompressor.status == .finished)
            #expect(end == stream.count)
            #expect(output == input)
        }
    }

    @Test func `a body far larger than the bound is unpacked in the window and the bound`() throws {
        var compressor = IETF.RFC.`1951`.Compressor()
        var stream: [Byte] = []
        let zeros = [Byte](repeating: Byte(0), count: 1 << 20)
        for _ in 0..<64 { compressor.update(zeros, into: &stream) }
        compressor.finish(into: &stream)

        var decompressor = IETF.RFC.`1951`.Decompressor()
        var handed: [Byte] = []
        var rest = stream[...]
        var total = 0
        var held = 0
        repeat {
            handed.removeAll(keepingCapacity: true)
            rest = rest[try decompressor.update(rest, into: &handed, maximum: 16_384)...]
            total += handed.count
            held = max(held, decompressor.inflated.bytes.count)
            #expect(handed.count <= 16_384)
        } while decompressor.status == .outputWaiting
        try decompressor.finish()
        #expect(total == 64 << 20)
        #expect(held <= IETF.RFC.`1951`.Inflated.largest)
    }
}
