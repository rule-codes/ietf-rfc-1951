public import Byte
internal import Standard_Library_Extensions

extension IETF.RFC.`1951` {

    public struct Compressor: Sendable {

        private(set) var input: [Byte]
        private(set) var tokens: [LZ77Token] = []
        private(set) var pending: Block?
        private var position: Int
        private var start: Int
        private var matcher: Matcher
        private var writer = BitWriter(into: [])
        private let isStored: Bool
        private let effort: Effort

        public init(level: Level = .balanced, window: Window = .largest) {
            self.init(level: level, window: window, known: [])
        }

        public init<Bytes>(level: Level = .balanced, window: Window = .largest, dictionary: Bytes)
        where Bytes: Swift::Collection, Bytes.Element == Byte {
            self.init(level: level, window: window, known: level == .none ? [] : Array(dictionary.suffix(window.size)))
        }

        private init(level: Level, window: Window, known: [Byte]) {
            input = known
            position = known.count
            start = known.count
            isStored = level == .none
            effort = Effort(level)
            matcher = Matcher(window: window, effort: effort)
        }
    }
}

extension IETF.RFC.`1951`.Compressor {

    private static var piece: Int { 65_536 }

    @specialized(where Input == UnsafeBufferPointer<Byte>, Output == [Byte])
    public mutating func update<Input, Output>(_ input: Input, into output: inout Output)
    where
        Input: Swift::Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
    {
        unsafe input.withUnsafeBufferPointer { bytes in
            var rest = unsafe bytes[...]
            while unsafe !rest.isEmpty {
                unsafe self.input.append(contentsOf: rest.prefix(Self.piece))
                unsafe rest = rest.dropFirst(Self.piece)
                encode()
                writer.give(to: &output)
                forget()
            }
        }
    }

    @specialized(where Output == [Byte])
    public mutating func flush<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        guard position < input.count || pending != nil else { return }
        encodeRest(count: IETF.RFC.`1951`.Window.largest.size, isFinal: false)
        IETF.RFC.`1951`.encodeStored([], isFinal: false, into: &writer)
        writer.give(to: &output)
    }

    @specialized(where Output == [Byte])
    public consuming func finish<Output>(into output: inout Output)
    where Output: RangeReplaceableCollection, Output.Element == Byte {
        encodeRest(count: input.count, isFinal: true)
        writer.alignToByte()
        writer.give(to: &output)
    }

    private var rest: ArraySlice<Byte> { input[position...] }

    private mutating func encode() {
        guard isStored else {
            guard input.count >= IETF.RFC.`1951`.Matcher.smallestFull else { return }
            return deflate(count: input.count, lookahead: IETF.RFC.`1951`.Matcher.lookahead)
        }
        while input.count &- position > IETF.RFC.`1951`.maxStoredBlockSize {
            let piece = rest.prefix(IETF.RFC.`1951`.maxStoredBlockSize)
            IETF.RFC.`1951`.encodeStored(piece, isFinal: false, into: &writer)
            position &+= piece.count
        }
    }

    private mutating func encodeRest(count: Int, isFinal: Bool) {
        if !isStored {
            deflate(count: count, lookahead: 0)
        }
        if let pending {
            pending.write(input, isFinal: isFinal, into: &writer)
        } else if isFinal || position < input.count {
            IETF.RFC.`1951`.encodeStored(rest, isFinal: isFinal, into: &writer)
        }
        pending = nil
        position = input.count
    }

    private mutating func deflate(count: Int, lookahead: Int) {
        while position &+ lookahead < input.count {
            matcher.start(count: count, after: position, in: input)
            if tokens.isEmpty {
                tokens.reserveCapacity(min(effort.tokens, input.count &- position))
            }
            let limit = IETF.RFC.`1951`.Block.Limit(
                tokens: effort.tokens,
                end: start &+ IETF.RFC.`1951`.Block.longest,
                lookahead: lookahead
            )
            matcher.encode(input, from: &position, upTo: limit, into: &tokens)
            guard tokens.count == limit.tokens || position >= limit.end || position == input.count else { return }
            endBlock()
        }
    }

    private mutating func endBlock() {
        let block = IETF.RFC.`1951`.Block(tokens, range: start..<position)
        tokens = []
        start = position
        guard pending?.absorb(block, always: effort.merges) != true else { return }
        pending?.write(input, isFinal: false, into: &writer)
        pending = block
    }

    private mutating func forget() {
        let window = IETF.RFC.`1951`.Window.largest.size
        let first = isStored ? position : min(pending?.range.lowerBound ?? start, max(position &- window, 0))
        let count = isStored ? first : first &- first & (window &- 1)
        guard count > 0, 2 &* count >= input.count else { return }
        input.removeFirst(count)
        position &-= count
        start &-= count
        pending?.slide(by: count)
        matcher.slide(by: count)
    }
}
