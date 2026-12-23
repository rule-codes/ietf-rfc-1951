internal import Byte

extension IETF.RFC.`1951` {

    struct Matcher {

        private var head: [UInt32]
        private var previous: [UInt32]
        private let window: Int
        private let effort: Effort

        init(count: Int, window: Window, effort: Effort) {
            var size = Window.smallest.size
            while size < count, size < Window.largest.size { size *= 2 }
            head = [UInt32](repeating: 0, count: size)
            previous = [UInt32](repeating: 0, count: min(size, window.size))
            self.window = window.size
            self.effort = effort
        }
    }
}

extension IETF.RFC.`1951`.Matcher {

    static let longest = 258

    static let shortest = 3

    mutating func encode(
        _ input: [Byte],
        from start: Int,
        into tokens: inout [IETF.RFC.`1951`.LZ77Token]
    ) -> Int {
        input.withUnsafeBytes { bytes in
            head.withUnsafeMutableBufferPointer { head in
                previous.withUnsafeMutableBufferPointer { previous in
                    let chains = unsafe Chains(bytes: bytes, head: head, previous: previous, window: window, effort: effort)
                    return chains.encode(from: start, into: &tokens)
                }
            }
        }
    }
}
