internal import Byte

extension IETF.RFC.`1951` {

    struct Inflated {
        private(set) var bytes: [Byte]
        private var count: Int
        private var given: Int
        private let reach: Int

        init(window: Window, dictionary: [Byte] = []) {
            let known = dictionary.suffix(Window.largest.size)
            bytes = Array(known)
            count = known.count
            given = known.count
            reach = window.size
        }
    }
}

extension IETF.RFC.`1951`.Inflated {

    static let slack = 1 << 9

    static let largest = 1 << 17

    var isFull: Bool { count >= bytes.count - Self.slack }

    var hasPending: Bool { given < count }

    func isReached(maximum: Int) -> Bool {
        count - given >= maximum
    }

    mutating func open(capacity: Int) {
        guard bytes.count == count else { return }
        grow(to: min(max(capacity, 2 * Self.slack) + count, Self.largest))
    }

    private mutating func grow(to capacity: Int) {
        bytes.reserveCapacity(capacity)
        bytes.append(contentsOf: repeatElement(Byte(0), count: capacity - bytes.count))
    }

    mutating func makeRoom<Output: RangeReplaceableCollection>(
        givingTo output: inout Output,
        maximum: Int
    ) -> Int where Output.Element == Byte {
        guard bytes.count == Self.largest else {
            grow(to: min(2 * bytes.count, Self.largest))
            return 0
        }
        let handed = give(to: &output, maximum: maximum)
        let window = IETF.RFC.`1951`.Window.largest.size
        let recent = (count - window)..<count
        bytes.withUnsafeMutableBytes { bytes in
            unsafe bytes.copyMemory(from: UnsafeRawBufferPointer(rebasing: bytes[recent]))
        }
        count = window
        given = window
        return handed
    }

    mutating func give<Output: RangeReplaceableCollection>(
        to output: inout Output,
        maximum: Int
    ) -> Int where Output.Element == Byte {
        let handed = min(count - given, maximum)
        guard handed > 0 else { return 0 }
        bytes.withUnsafeBufferPointer { bytes in
            unsafe output.append(contentsOf: UnsafeBufferPointer(rebasing: bytes[given..<(given + handed)]))
        }
        given += handed
        return handed
    }

    mutating func withTail<Value, Failure: Swift::Error>(
        maximum: Int,
        _ body: (inout Tail) throws(Failure) -> Value
    ) throws(Failure) -> Value {
        var end = count
        defer { count = end }
        let reach = reach
        let physical = bytes.count - Self.slack
        let limit = maximum < physical - given ? given + maximum : physical
        return try bytes.withUnsafeMutableBufferPointer { bytes throws(Failure) in
            guard let base = bytes.baseAddress else { preconditionFailure("The buffer is never empty") }
            var tail = unsafe Tail(UnsafeMutableRawPointer(base), limit: limit, count: end, reach: reach)
            defer { end = tail.count }
            return try body(&tail)
        }
    }
}
