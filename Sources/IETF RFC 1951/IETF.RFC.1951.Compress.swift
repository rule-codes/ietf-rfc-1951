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
        var compressor = Compressor(level: level, window: window)
        compressor.update(input, into: &output)
        compressor.finish(into: &output)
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

    static func withBytes<Bytes, Value>(
        of bytes: Bytes,
        _ body: (UnsafeBufferPointer<Byte>) -> Value
    ) -> Value where Bytes: Swift::Collection, Bytes.Element == Byte {
        bytes.withContiguousStorageIfAvailable(body) ?? Array(bytes).withUnsafeBufferPointer(body)
    }
}
