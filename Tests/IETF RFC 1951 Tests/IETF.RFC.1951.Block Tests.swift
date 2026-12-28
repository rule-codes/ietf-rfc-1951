import Byte
import Random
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

    @Test func `codes of its own are left out only where they take more bits than the fixed ones`() throws {
        var rng = Random.Splitmix64(seed: 6)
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
            let codes = try IETF.RFC.`1951`.DynamicCodes(literals: literals, distances: distances)
            let own = codes.size + codes.literals.cost(literals) + codes.distances.cost(distances)
            let fixed =
                IETF.RFC.`1951`.fixedLiteralBook.cost(literals) + IETF.RFC.`1951`.fixedDistanceBook.cost(distances)
            #expect(own > fixed)
        }
        #expect(omitted > 100)
    }

    @Test(arguments: [0, 1, 65_534, 65_535, 65_536, 131_070, 131_071, 524_287, 524_288])
    func `the size of a stored block holds up to the longest one`(count: Int) {
        let input = [Byte](repeating: Byte(7), count: count)
        let none = [UInt64](repeating: 0, count: 286)
        let costly = [UInt64(1) << 30] + none.dropFirst()
        let counts = IETF.RFC.`1951`.Counts(literals: costly, distances: [UInt64](repeating: 0, count: 30), bytes: count)
        for phase in 0..<8 {
            var writer = IETF.RFC.`1951`.BitWriter(into: [])
            writer.writeBits(0, count: phase)
            IETF.RFC.`1951`.encodeStored(input[...], isFinal: false, into: &writer)
            #expect(counts.size(phase: phase) == writer.finish().count * 8 - phase)
        }
    }

    @Test(arguments: [(3, 1), (258, 32_768)])
    func `the size of a block of the most tokens is what it takes`(length: Int, distance: Int) throws {
        let count = IETF.RFC.`1951`.Block.largest
        let tokens = [IETF.RFC.`1951`.LZ77Token](repeating: .reference(length: length, distance: distance), count: count)
        let counts = IETF.RFC.`1951`.Counts(tokens, bytes: count * length)
        let extra = Reference.lengthCode(length).extraBits + Reference.distanceCode(distance).extraBits
        let word = Reference.lengthCode(length).code < 280 ? 7 : 8
        #expect(counts.fixedSize == 3 + count * (word + 5 + extra) + 7)
        var writer = IETF.RFC.`1951`.BitWriter(into: [])
        let codes = try #require(counts.codes)
        writer.writeBits(0, count: 3)
        codes.write(into: &writer)
        IETF.RFC.`1951`.encode(tokens, codes.literals, codes.distances, into: &writer)
        let phase = writer.phase
        #expect(counts.dynamicSize == writer.finish().count * 8 - (8 - phase) % 8)
    }

    @Test func `a block of more symbols than words of 15 bits has only the fixed codes`() {
        let distances = [UInt64](repeating: 0, count: 30)
        let few = [UInt64(1) << 30] + [UInt64](repeating: 1, count: 285)
        #expect(IETF.RFC.`1951`.Counts(literals: few, distances: distances, bytes: 1 << 40).codes != nil)
        let many = few + [UInt64](repeating: 1, count: 1 << 15)
        let counts = IETF.RFC.`1951`.Counts(literals: many, distances: distances, bytes: 1 << 40)
        #expect(counts.codes == nil)
        #expect(counts.size(phase: 0) == counts.fixedSize)
    }

    private static func block(_ input: [Byte], from start: Int = 0) -> IETF.RFC.`1951`.Block {
        IETF.RFC.`1951`.Block(input.map { .literal($0) }, range: start..<(start + input.count))
    }

    @Test func `blocks join always where they are stored, and else only where that is asked`() {
        func joins(_ first: [Byte], _ second: [Byte], always: Bool) -> Bool {
            var block = Self.block(first)
            let next = Self.block(second, from: first.count)
            let size = block.counts.size(phase: 0) + next.counts.size(phase: 0)
            guard block.absorb(next, always: always) else { return false }
            #expect(block.range == 0..<(first.count + second.count))
            #expect(block.counts.size(phase: 0) <= size)
            return true
        }
        let text = Corpus.text(4000)
        let noise = Corpus.random(4000)
        #expect(!joins(text, text, always: false))
        #expect(joins(text, text, always: true))
        #expect(joins(noise, noise, always: false))
        #expect(!joins(noise, text, always: false))
        #expect(!joins(noise, text, always: true))
    }

    @Test func `stored blocks join also where that takes as many bits`() {
        var block = Self.block(Corpus.random(65_535))
        let next = Self.block(Corpus.random(65_535, seed: 8), from: 65_535)
        let size = block.counts.size(phase: 0) + next.counts.size(phase: 0)
        let joins = block.absorb(next, always: false)
        #expect(joins)
        #expect(block.counts.size(phase: 0) == size)
    }

    @Test func `joined blocks hold at most 131,072 tokens`() {
        let half = [Byte](repeating: Byte(65), count: 65_536)
        var block = Self.block(half)
        let first = block.absorb(Self.block(half, from: 65_536), always: true)
        #expect(first)
        let second = block.absorb(Self.block([Byte(65)], from: 131_072), always: true)
        #expect(!second)
    }

    @Test func `joined blocks hold at most 524,288 bytes`() {
        func block(_ range: Range<Int>) -> IETF.RFC.`1951`.Block {
            IETF.RFC.`1951`.Block([.reference(length: 258, distance: 1)], range: range)
        }
        var longest = block(0..<262_144)
        let first = longest.absorb(block(262_144..<524_288), always: true)
        #expect(first)
        var longer = block(0..<262_144)
        let second = longer.absorb(block(262_144..<524_289), always: true)
        #expect(!second)
    }

    @Test(
        arguments: [
            ([0, 10, 256], 86),
            ([0, 1, 2, 256], 76),
            ([0, 3, 7, 256], 84),
        ] as [([Int], Int)]
    )
    func `the least size counts each gap and each start of a run by its cheapest form`(symbols: [Int], size: Int) throws {
        var literals = [UInt64](repeating: 0, count: 286)
        let distances = [UInt64](repeating: 0, count: 30)
        for symbol in symbols { literals[symbol] = 1 }
        #expect(IETF.RFC.`1951`.Counts.leastSize(literals: literals, distances: distances) == size)
        let codes = try IETF.RFC.`1951`.DynamicCodes(literals: literals, distances: distances)
        #expect(size <= codes.size + codes.literals.cost(literals))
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
