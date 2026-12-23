public import Byte

extension IETF.RFC.`1951` {

    @discardableResult
    public static func decompress<Input, Output>(
        _ input: Input,
        into output: inout Output,
        window: Window = .largest
    ) throws(Error) -> Input.Index
    where
        Input: Swift::Collection,
        Input.Element == Byte,
        Output: RangeReplaceableCollection,
        Output.Element == Byte
    {
        guard !input.isEmpty else {
            throw .empty
        }
        var decompressor = Decompressor(window: window)
        let end = try decompressor.update(input, into: &output)
        try decompressor.finish()
        return end
    }

    public static func decompress<Bytes>(
        _ input: Bytes,
        window: Window = .largest
    ) throws(Error) -> [Byte] where Bytes: Swift::Collection, Bytes.Element == Byte {
        var output: [Byte] = []
        try decompress(input, into: &output, window: window)
        return output
    }
}
