import Byte
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Damage Tests` {
    private typealias Refusal = IETF.RFC.`1951`.Error

    @discardableResult
    private static func update(_ stream: [Byte]) throws(Refusal) -> [Byte] {
        var decompressor = IETF.RFC.`1951`.Decompressor()
        var output: [Byte] = []
        try decompressor.update(stream, into: &output)
        return output
    }

    private static func bytes(_ write: (inout Reference.BitWriter) -> Void) -> [Byte] {
        var writer = Reference.BitWriter()
        write(&writer)
        return writer.finish()
    }

    private static func dynamic(_ literal: [Int], _ distance: [Int], then bits: [UInt8] = []) -> [Byte] {
        bytes { writer in
            Corpus.writeDynamicHeader(
                literalLengths: literal,
                distanceLengths: distance,
                codeLengthLengths: [Int](repeating: 4, count: 13) + [Int](repeating: 5, count: 6),
                useRuns: false,
                isFinal: true,
                into: &writer
            )
            for bit in bits { writer.writeBit(bit) }
        }
    }

    private static let complete = [Int](repeating: 8, count: 255) + [9, 9]

    private static let onlyA = [Int](repeating: 0, count: 65) + [1] + [Int](repeating: 0, count: 190)

    private static let referring = onlyA + [2] + [Int](repeating: 0, count: 27) + [2]

    @Test(arguments: [286, 287] as [UInt32])
    func `HLIT of 287 and 288 is refused in the first byte: 3.2.7 gives 257 to 286`(last: UInt32) {
        let stream = Self.bytes { writer in
            writer.writeBits(0b101, count: 3)
            writer.writeBits(last - 256, count: 5)
        }
        #expect(stream.count == 1)
        #expect(throws: Refusal.invalidLiteralLengthTree) { try Self.update(stream) }
    }

    @Test func `the first byte of NLEN that is no complement of LEN is refused: 3.2.4`() throws {
        #expect(throws: Refusal.invalidStoredBlockLength) {
            try Self.update([Byte(1), Byte(5), Byte(0), Byte(0xFB)])
        }
        #expect(try Self.update([Byte(1), Byte(5), Byte(0), Byte(0xFA)]).isEmpty)
        #expect(throws: Refusal.invalidStoredBlockLength) {
            try Self.update([Byte(1), Byte(5), Byte(0), Byte(0xFA), Byte(0xFE)])
        }
    }

    @Test(arguments: [[1, 1, 1], [1, 2, 0, 0], [0, 0, 0, 0], [0, 0, 0, 1], [7, 7, 7, 7]] as [[UInt32]])
    func `a code for the lengths that is no whole tree is refused at its last length: 3.2.1`(lengths: [UInt32]) {
        let stream = Self.bytes { writer in
            writer.writeBits(0b101, count: 3)
            writer.writeBits(0, count: 14)
            for length in lengths { writer.writeBits(length, count: 3) }
        }
        #expect(throws: Refusal.invalidCodeLengthCodes) { try Self.update(stream) }
    }

    @Test func `a run longer than the lengths left is refused before its whole count is read: 3.2.7`() {
        let stream = Self.bytes { writer in
            writer.writeBits(0b101, count: 3)
            writer.writeBits(0, count: 14)
            for length in [0, 0, 1, 1] as [UInt32] { writer.writeBits(length, count: 3) }
            for count in [138, 110] as [UInt32] {
                writer.writeBit(1)
                writer.writeBits(count - 11, count: 7)
            }
            writer.writeBit(1)
        }
        #expect(stream.count == 6)
        #expect(throws: Refusal.invalidLiteralLengthTree) { try Self.update(stream) }
    }

    @Test func `a literal code with words left over is refused at the header: 3.2.1`() {
        #expect(throws: Refusal.invalidLiteralLengthTree) {
            try Self.update(Self.dynamic([Int](repeating: 9, count: 257), [0]))
        }
        #expect(throws: Refusal.invalidLiteralLengthTree) {
            try Self.update(Self.dynamic([Int](repeating: 0, count: 256) + [2], [0]))
        }
    }

    @Test func `a block without a code for its end is refused at the header: 3.2.7`() {
        #expect(throws: Refusal.invalidLiteralLengthTree) {
            try Self.update(Self.dynamic([Int](repeating: 8, count: 256) + [0], [0]))
        }
    }

    @Test(arguments: [[2], [2, 2], [1, 2], [0, 0, 15]])
    func `a distance code with words left over is refused at the header: 3.2.1`(lengths: [Int]) {
        #expect(throws: Refusal.invalidDistanceTree) { try Self.update(Self.dynamic(Self.complete, lengths)) }
    }

    @Test(arguments: [[0], [1], [0, 1], [Int](repeating: 5, count: 32), [Int](repeating: 0, count: 32)])
    func `distance codes that 3.2.7 allows are read: none, one of one bit, and 1 to 32 lengths`(lengths: [Int]) throws {
        let stream = Self.dynamic(Self.onlyA + [1], lengths, then: [0, 0, 1])
        #expect(try IETF.RFC.`1951`.decompress(stream) == [Byte](utf8: "AA"))
    }

    @Test func `a block of nothing but its end may have a code of one bit`() throws {
        let onlyEnd = [Int](repeating: 0, count: 256) + [1]
        #expect(try IETF.RFC.`1951`.decompress(Self.dynamic(onlyEnd, [0], then: [0])).isEmpty)
        #expect(throws: Refusal.invalidHuffmanCode) { try Self.update(Self.dynamic(onlyEnd, [0], then: [1])) }
    }

    @Test func `a length in a block without distance codes is refused: 3.2.7 has all literals there`() {
        #expect(throws: Refusal.invalidHuffmanCode) {
            try Self.update(Self.dynamic(Self.referring, [0], then: [0, 1, 1]))
        }
        #expect(throws: Refusal.invalidHuffmanCode) {
            try Self.update(Self.dynamic(Self.referring, [0], then: [0, 1, 1] + [UInt8](repeating: 0, count: 40)))
        }
    }

    @Test func `the unused word of a distance code of one bit is refused when it is read: 3.2.7`() {
        #expect(throws: Refusal.invalidHuffmanCode) {
            try Self.update(Self.dynamic(Self.referring, [1], then: [0, 1, 1, 0, 0, 0, 0, 0, 1]))
        }
    }

    private static func fixed(distanceCode: UInt32) -> [Byte] {
        bytes { writer in
            writer.writeBits(0b011, count: 3)
            writer.writeBitsReversed(0x30 + 65, count: 8)
            writer.writeBitsReversed(1, count: 7)
            writer.writeBitsReversed(distanceCode, count: 5)
        }
    }

    @Test func `a distance past the beginning of the output is refused before its extra bits: 3.2.3`() {
        #expect(throws: Refusal.distanceTooFar) { try Self.update(Self.dynamic(Self.referring, [1], then: [1, 1])) }
        #expect(throws: Refusal.distanceTooFar) { try Self.update(Self.fixed(distanceCode: 29)) }
    }

    @Test(arguments: [30, 31] as [UInt32])
    func `distance codes 30 and 31 are refused when they are read: 3.2.6`(code: UInt32) {
        #expect(throws: Refusal.invalidDistanceCode(Int(code))) { try Self.update(Self.fixed(distanceCode: code)) }
    }
}
