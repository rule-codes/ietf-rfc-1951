import Byte
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Matcher Tests` {
    private static func tokens(
        _ input: [Byte],
        level: IETF.RFC.`1951`.Level,
        window: IETF.RFC.`1951`.Window = .largest
    ) -> [String] {
        var matcher = IETF.RFC.`1951`.Matcher(window: window, effort: IETF.RFC.`1951`.Effort(level))
        matcher.start(count: input.count, after: 0, in: input)
        let limit = IETF.RFC.`1951`.Block.Limit(tokens: 1000, end: input.count, lookahead: 0)
        var position = 0
        var tokens: [IETF.RFC.`1951`.LZ77Token] = []
        matcher.encode(input, from: &position, upTo: limit, into: &tokens)
        #expect(position == input.count)
        return tokens.map { token in
            switch token.value {
            case .literal: "literal"
            case .reference(let length, let distance): "\(length) from \(distance)"
            }
        }
    }

    private static func literals(_ count: Int) -> [String] {
        [String](repeating: "literal", count: count)
    }

    @Test func `a longer match one byte on is taken, where the level looks for it`() {
        let input = [Byte](utf8: "abcX" + "bcdefghijY" + "abcdefghij")
        #expect(Self.tokens(input, level: .balanced) == Self.literals(15) + ["9 from 11"])
        #expect(Self.tokens(input, level: .fast) == Self.literals(4) + ["literal"] + Self.literals(9) + ["3 from 14", "7 from 11"])
    }

    @Test func `a match is found that starts inside an earlier match`() {
        func bytes(_ values: Range<UInt8>) -> [Byte] { values.map { Byte($0) } }
        let input = bytes(100..<120) + bytes(0..<100) + bytes(100..<120) + bytes(120..<250) + bytes(105..<120)
        #expect(
            Self.tokens(input, level: .balanced, window: .smallest)
                == Self.literals(120) + ["20 from 120"] + Self.literals(130) + ["15 from 145"]
        )
    }

    @Test func `the longest of twelve matches is found, though it is the oldest`() {
        let input = [Byte](utf8: "abcdefghij" + "KLMNOPQRSTU".map { "abc\($0)" }.joined() + "abcdefghij")
        #expect(Self.tokens(input, level: .balanced).last == "10 from 54")
    }

    @Test(arguments: 1...9)
    func `a match ends with the input, whatever lies behind it in memory`(removed: Int) {
        var input = [Byte](utf8: "abcdefghijklmnopABabcdefghijklmnopAB")
        input.removeLast(removed)
        #expect(Self.tokens(input, level: .best) == Self.literals(18) + ["\(18 - removed) from 18"])
    }
}
