import Byte
import Random
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Compressor Tests` {
    @Test(arguments: IETF.RFC.`1951`.Level.allCases)
    func `every split into two pieces gives the bytes of the whole`(level: IETF.RFC.`1951`.Level) {
        let input = Corpus.text(400)
        let whole = IETF.RFC.`1951`.compress(input, level: level)
        for split in 0...input.count {
            #expect(Corpus.deflated([input[..<split], input[split...]], level: level) == whole)
        }
    }

    @Test(arguments: IETF.RFC.`1951`.Level.allCases)
    func `seeded splits of larger inputs give the bytes of the whole`(level: IETF.RFC.`1951`.Level) throws {
        var rng = Random.Splitmix64(seed: 61)
        for input in [Corpus.text(150_000), Corpus.runs(700_000), Corpus.random(140_000), Corpus.image(70_000)] {
            for window in [IETF.RFC.`1951`.Window.smallest, .largest] {
                let whole = IETF.RFC.`1951`.compress(input, level: level, window: window)
                #expect(try IETF.RFC.`1951`.decompress(whole, window: window) == input)
                for largest in [700, 90_000] {
                    let pieces = Corpus.pieces(of: input, upTo: largest, using: &rng)
                    #expect(Corpus.deflated(pieces, level: level, window: window) == whole)
                }
            }
        }
    }

    @Test func `pieces of one byte give the bytes of the whole`() {
        let input = Corpus.text(40_000)
        #expect(Corpus.deflated(input.indices.map { input[$0...$0] }) == IETF.RFC.`1951`.compress(input))
    }

    @Test(arguments: IETF.RFC.`1951`.Level.allCases)
    func `what was given before a flush is readable after it`(level: IETF.RFC.`1951`.Level) throws {
        var rng = Random.Splitmix64(seed: 62)
        let input = Corpus.text(90_000) + Corpus.random(70_000)
        var compressor = IETF.RFC.`1951`.Compressor(level: level)
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        var given = 0
        for piece in Corpus.pieces(of: input, upTo: 30_000, using: &rng) {
            var stream: [Byte] = []
            compressor.update(piece, into: &stream)
            compressor.flush(into: &stream)
            if !piece.isEmpty {
                #expect(stream.suffix(4).map(\.underlying) == [0, 0, 0xFF, 0xFF])
            }
            try decompressor.update(stream, into: &output)
            given += piece.count
            #expect(output.count == given)
        }
        #expect(!decompressor.isFinished)
        var end: [Byte] = []
        compressor.finish(into: &end)
        try decompressor.update(end, into: &output)
        try decompressor.finish()
        #expect(output == input)
    }

    @Test func `a flush with nothing new writes nothing`() {
        var compressor = IETF.RFC.`1951`.Compressor()
        var output: [Byte] = []
        compressor.flush(into: &output)
        #expect(output.isEmpty)
        compressor.update([Byte(1)], into: &output)
        compressor.flush(into: &output)
        let count = output.count
        compressor.flush(into: &output)
        #expect(output.count == count)
    }

    @Test(arguments: [IETF.RFC.`1951`.Level.fast, .balanced, .best])
    func `a dictionary makes a short input shorter, and is needed to read it`(level: IETF.RFC.`1951`.Level) throws {
        let dictionary = Corpus.random(40_000)
        for input in [Array(dictionary.suffix(300)), Array(dictionary.suffix(30_000)) + dictionary] {
            var compressor = IETF.RFC.`1951`.Compressor(level: level, dictionary: dictionary)
            var stream: [Byte] = []
            for byte in input.prefix(280) { compressor.update([byte], into: &stream) }
            compressor.update(input.dropFirst(280), into: &stream)
            compressor.finish(into: &stream)
            #expect(stream.count < IETF.RFC.`1951`.compress(input, level: level).count)

            var known = IETF.RFC.`1951`.Decompressor(dictionary: dictionary)
            var output: [Byte] = []
            try known.update(stream, into: &output)
            try known.finish()
            #expect(output == input)
            #expect(throws: IETF.RFC.`1951`.Error.distanceTooFar) { try IETF.RFC.`1951`.decompress(stream) }
        }
    }

    @Test func `a stored stream needs no dictionary, so one that was given changes nothing`() throws {
        let dictionary = Corpus.text(40_000)
        let input = Array(dictionary.suffix(70_000))
        var compressor = IETF.RFC.`1951`.Compressor(level: .none, dictionary: dictionary)
        var stream: [Byte] = []
        compressor.update(input, into: &stream)
        compressor.finish(into: &stream)
        #expect(stream == IETF.RFC.`1951`.compress(input, level: .none))
        #expect(try IETF.RFC.`1951`.decompress(stream) == input)
    }

    @Test func `an update hands over what it has finished`() {
        let input = Corpus.random(1_000_000)
        for (level, waiting) in [(IETF.RFC.`1951`.Level.none, 65_535), (.fast, 2 * IETF.RFC.`1951`.Block.longest)] {
            var compressor = IETF.RFC.`1951`.Compressor(level: level)
            var stream: [Byte] = []
            for _ in 0..<3 { compressor.update(input, into: &stream) }
            #expect(stream.count >= 3 * input.count - waiting)
        }
    }

    @Test func `a long stream is held in a bounded buffer`() throws {
        #if DEBUG
            let count = 4 << 20
        #else
            let count = 64 << 20
        #endif
        let piece = Corpus.runs(1 << 20)
        var compressor = IETF.RFC.`1951`.Compressor(level: .fast)
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var read = 0
        var held = 0
        func check(_ stream: [Byte]) throws {
            var output: [Byte] = []
            try decompressor.update(stream, into: &output)
            #expect(output.indices.allSatisfy { output[$0] == piece[(read + $0) % piece.count] })
            read += output.count
        }
        for _ in 0..<(count / piece.count) {
            var stream: [Byte] = []
            compressor.update(piece, into: &stream)
            held = max(held, compressor.input.capacity)
            try check(stream)
            #expect(decompressor.inflated.bytes.count <= IETF.RFC.`1951`.Inflated.largest)
        }
        var end: [Byte] = []
        compressor.finish(into: &end)
        try check(end)
        try decompressor.finish()
        #expect(read == count)
        #expect(held <= 8 * IETF.RFC.`1951`.Block.longest)
    }
}
