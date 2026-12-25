public import Byte
public import Cardinal

extension IETF.RFC.`1951` {

    public struct Decompressor: Sendable {

        private(set) var inflated: Inflated
        private var held = BitReader.Held()
        private var step = Step.header
        private var isLast = false
        private var isPaused = false

        public init(window: Window = .largest) {
            inflated = Inflated(window: window)
        }

        public init<Bytes>(window: Window = .largest, dictionary: Bytes)
        where Bytes: Swift::Collection, Bytes.Element == Byte {
            inflated = Inflated(window: window, dictionary: Array(dictionary))
        }
    }
}

extension IETF.RFC.`1951`.Decompressor {

    private enum Step {

        case header

        case stored(Int)

        case lengths(IETF.RFC.`1951`.Trees.Reading?)

        case symbols(IETF.RFC.`1951`.Trees)

        case ended

        case failed(IETF.RFC.`1951`.Error)
    }

    public var isFinished: Bool {
        guard case .ended = step else { return false }
        return !isPaused && !inflated.hasPending
    }

    public var status: Status {
        if isPaused || inflated.hasPending { return .outputWaiting }
        if case .ended = step { return .finished }
        return .needsInput
    }

    @specialized(where Input == UnsafeBufferPointer<Byte>, Output == [Byte])
    @discardableResult
    public mutating func update<Input, Output>(
        _ input: Input,
        into output: inout Output
    ) throws(IETF.RFC.`1951`.Error) -> Input.Index
    where
        Input: Swift::Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
    {
        try update(input, into: &output, maximum: .max)
    }

    @specialized(where Input == UnsafeBufferPointer<Byte>, Output == [Byte])
    @discardableResult
    public mutating func update<Input, Output>(
        _ input: Input,
        into output: inout Output,
        maximum: Cardinal
    ) throws(IETF.RFC.`1951`.Error) -> Input.Index
    where
        Input: Swift::Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
    {
        let used = unsafe IETF.RFC.`1951`.withBytes(of: input) { bytes in
            unsafe read(UnsafeRawBufferPointer(bytes), into: &output, maximum: Int(clamping: maximum))
        }
        if case .failed(let error) = step { throw error }
        return input.index(input.startIndex, offsetBy: used)
    }

    public func finish() throws(IETF.RFC.`1951`.Error) {
        switch step {
        case .ended: return
        case .failed(let error): throw error
        case .header, .stored, .lengths, .symbols: throw .unexpectedEndOfInput
        }
    }

    private mutating func read<Output: RangeReplaceableCollection>(
        _ bytes: UnsafeRawBufferPointer,
        into output: inout Output,
        maximum: Int
    ) -> Int where Output.Element == Byte {
        var room = maximum - inflated.give(to: &output, maximum: maximum)
        isPaused = inflated.hasPending
        guard !isPaused else { return 0 }
        inflated.open(capacity: 4 * bytes.count)
        var reader = unsafe IETF.RFC.`1951`.BitReader(bytes, held: held)
        do throws(IETF.RFC.`1951`.Error) {
            while try advance(&reader, into: &output, room: &room) {}
        } catch {
            step = .failed(error)
        }
        room -= inflated.give(to: &output, maximum: room)
        if isPaused || inflated.hasPending {
            reader.giveBack()
        }
        held = reader.held
        return reader.position
    }

    private mutating func advance<Output: RangeReplaceableCollection>(
        _ reader: inout IETF.RFC.`1951`.BitReader,
        into output: inout Output,
        room: inout Int
    ) throws(IETF.RFC.`1951`.Error) -> Bool where Output.Element == Byte {
        switch step {
        case .header:
            return try readHeader(&reader)

        case .stored(let count):
            let copied = inflated.withTail(maximum: room) { reader.copy(maximum: count, into: &$0) }
            guard copied < count else {
                endBlock(&reader)
                return true
            }
            step = .stored(count - copied)
            return proceed(into: &output, room: &room)

        case .lengths(nil):
            guard let reading = try IETF.RFC.`1951`.Trees.Reading(from: &reader) else { return false }
            step = .lengths(reading)
            return true

        case .lengths(var reading?):
            step = .lengths(nil)
            guard let trees = try reading.trees(from: &reader) else {
                step = .lengths(reading)
                return false
            }
            step = .symbols(trees)
            return true

        case .symbols(let trees):
            let pause = try inflated.withTail(maximum: room) { tail throws(IETF.RFC.`1951`.Error) in
                try trees.decode(from: &reader, into: &tail)
            }
            switch pause {
            case .endOfInput: return false
            case .endOfBlock: endBlock(&reader)
            case .noRoom: return proceed(into: &output, room: &room)
            }
            return true

        case .ended, .failed:
            return false
        }
    }

    private mutating func proceed<Output: RangeReplaceableCollection>(
        into output: inout Output,
        room: inout Int
    ) -> Bool where Output.Element == Byte {
        if inflated.isReached(maximum: room) {
            isPaused = true
            return false
        }
        guard inflated.isFull else { return false }
        room -= inflated.makeRoom(givingTo: &output, maximum: room)
        return true
    }

    private mutating func readHeader(
        _ reader: inout IETF.RFC.`1951`.BitReader
    ) throws(IETF.RFC.`1951`.Error) -> Bool {
        reader.refill()
        var next = reader
        guard let last = next.take(1), let type = next.take(2) else { return false }
        switch IETF.RFC.`1951`.BlockType(rawValue: UInt8(type)) {
        case .stored:
            next.alignToByte()
            guard let count = next.take(16) else { return false }
            let read = min(next.available, 16)
            guard next.known(read) == ~count & (1 << UInt32(read) - 1) else { throw .invalidStoredBlockLength }
            guard next.take(16) != nil else { return false }
            next.rewind()
            step = .stored(Int(count))

        case .fixedHuffman:
            step = .symbols(.fixed)

        case .dynamicHuffman:
            step = .lengths(nil)

        case .reserved, nil:
            throw .invalidBlockType(Byte(UInt8(type)))
        }
        isLast = last == 1
        reader = next
        return true
    }

    private mutating func endBlock(_ reader: inout IETF.RFC.`1951`.BitReader) {
        guard isLast else {
            step = .header
            return
        }
        reader.rewind()
        step = .ended
    }
}
