internal import Byte

extension IETF.RFC.`1951` {

    struct Matcher {

        private var head: [UInt32] = []
        private var previous: [UInt32] = []
        private var origin: UInt32 = 0
        private var known: Chains.Match?
        private let window: Int
        private let effort: Effort

        init(window: Window, effort: Effort) {
            self.window = window.size
            self.effort = effort
        }
    }
}

extension IETF.RFC.`1951`.Matcher {

    static let longest = 258

    static let shortest = 3

    static let lookahead = longest + 1

    static let smallestFull = IETF.RFC.`1951`.Window.largest.size / 2 + 1

    mutating func start(count: Int, after known: Int, in input: [Byte]) {
        guard head.isEmpty else { return }
        var size = IETF.RFC.`1951`.Window.smallest.size
        while size < count, size < IETF.RFC.`1951`.Window.largest.size { size *= 2 }
        head = [UInt32](repeating: 0, count: size)
        previous = [UInt32](repeating: 0, count: min(size, window))
        guard known > 0 else { return }
        withChains(over: input) { $0.learn(0..<known) }
    }

    mutating func encode(
        _ input: [Byte],
        from position: inout Int,
        upTo limit: IETF.RFC.`1951`.Block.Limit,
        into tokens: inout [IETF.RFC.`1951`.LZ77Token]
    ) {
        var match = known
        withChains(over: input) { $0.encode(from: &position, resuming: &match, upTo: limit, into: &tokens) }
        known = match
    }

    mutating func endBlock() {
        known = nil
    }

    mutating func slide(by count: Int) {
        origin &+= UInt32(truncatingIfNeeded: count)
    }

    private mutating func withChains(over input: [Byte], _ body: (Chains) -> Void) {
        input.withUnsafeBytes { bytes in
            head.withUnsafeMutableBufferPointer { head in
                previous.withUnsafeMutableBufferPointer { previous in
                    unsafe body(
                        Chains(bytes: bytes, head: head, previous: previous, origin: origin, window: window, effort: effort)
                    )
                }
            }
        }
    }
}
