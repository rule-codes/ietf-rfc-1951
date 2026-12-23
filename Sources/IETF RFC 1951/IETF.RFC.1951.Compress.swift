public import Byte

extension IETF.RFC.`1951` {

    public static func compress<Input, Output>(
        _ input: Input,
        into output: inout Output,
        level: Level = .balanced,
        window: Window = .largest
    )
    where
        Input: Swift::Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
    {
        let input = Array(input)
        var writer = BitWriter(into: [])
        if input.isEmpty || level == .none {
            encodeStored(input[...], isFinal: true, into: &writer)
        } else {
            deflate(input, effort: Effort(level), window: window, into: &writer)
        }
        output.append(contentsOf: writer.finish())
    }

    public static func compress<Bytes>(
        _ input: Bytes,
        level: Level = .balanced,
        window: Window = .largest
    ) -> [Byte] where Bytes: Swift::Collection, Bytes.Element == Byte {
        var output: [Byte] = []
        compress(input, into: &output, level: level, window: window)
        return output
    }

    private static func deflate(
        _ input: [Byte],
        effort: Effort,
        window: Window,
        into writer: inout BitWriter
    ) {
        var matcher = Matcher(count: input.count, window: window, effort: effort)
        var pending: Block?
        var position = 0
        while position < input.count {
            var tokens: [LZ77Token] = []
            tokens.reserveCapacity(min(effort.tokens, input.count - position))
            let end = matcher.encode(input, from: position, into: &tokens)
            let block = Block(tokens, range: position..<end)
            position = end
            guard pending?.absorb(block, always: effort.merges) != true else { continue }
            pending?.write(input, isFinal: false, into: &writer)
            pending = block
        }
        pending?.write(input, isFinal: true, into: &writer)
    }
}
