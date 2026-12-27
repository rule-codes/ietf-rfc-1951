import Byte
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Window Tests` {
    @Test(arguments: UInt8(8)...15)
    func `each window holds two to the power of its bits`(bits: UInt8) throws {
        let window = try IETF.RFC.`1951`.Window(bits: bits)
        #expect(window.bits == bits)
        #expect(window.size == 1 << Int(bits))
        #expect(window >= .smallest)
        #expect(window <= .largest)
    }

    @Test func `a window of fewer bits is the smaller one`() {
        #expect(IETF.RFC.`1951`.Window.smallest < .largest)
        #expect(!(IETF.RFC.`1951`.Window.largest < .smallest))
    }

    @Test(arguments: [UInt8(0), 7, 16, 255])
    func `any other window is refused`(bits: UInt8) {
        #expect(throws: IETF.RFC.`1951`.Error.invalidWindow(bits)) { try IETF.RFC.`1951`.Window(bits: bits) }
    }

    @Test(arguments: UInt8(8)...15)
    func `no distance written is beyond the window, and one is refused when read`(bits: UInt8) throws {
        let window = try IETF.RFC.`1951`.Window(bits: bits)
        let input = Corpus.text(6000) + Corpus.runs(2000)
        for level in IETF.RFC.`1951`.Level.allCases {
            let stream = IETF.RFC.`1951`.compress(input, level: level, window: window)
            #expect(try IETF.RFC.`1951`.decompress(stream, window: window) == input)
        }
        let literals: [IETF.RFC.`1951`.LZ77Token] = (0...window.size).map { _ in .literal(Byte(1)) }
        let within = Corpus.fixedStream(literals + [.reference(length: 3, distance: window.size)])
        #expect(try IETF.RFC.`1951`.decompress(within, window: window).count == window.size + 4)
        guard window < .largest else { return }
        let beyond = Corpus.fixedStream(literals + [.reference(length: 3, distance: window.size + 1)])
        #expect(throws: IETF.RFC.`1951`.Error.distanceBeyondWindow) {
            try IETF.RFC.`1951`.decompress(beyond, window: window)
        }
        #expect(try IETF.RFC.`1951`.decompress(beyond).count == window.size + 4)
    }

    @Test func `a match reaches back over the whole window`() throws {
        let once = Corpus.random(32_768)
        let stream = IETF.RFC.`1951`.compress(once + once)
        #expect(stream.count < once.count + 400)
        #expect(try IETF.RFC.`1951`.decompress(stream) == once + once)
        let half = try IETF.RFC.`1951`.Window(bits: 14)
        #expect(IETF.RFC.`1951`.compress(once + once, window: half).count > 2 * once.count)
    }
}
