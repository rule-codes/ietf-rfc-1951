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

        var inflated = Inflated(capacity: input.count * 4, reach: window.size)
        defer { inflated.deallocate() }
        let outcome =
            input.withContiguousStorageIfAvailable { bytes in
                Result { () throws(Error) in
                    try unsafe inflate(UnsafeRawBufferPointer(bytes), into: &inflated)
                }
            }
            ?? Array(input).withUnsafeBytes { bytes in
                Result { () throws(Error) in
                    try unsafe inflate(bytes, into: &inflated)
                }
            }
        inflated.append(to: &output)
        return input.index(input.startIndex, offsetBy: try outcome.get())
    }

    private static func inflate(
        _ bytes: UnsafeRawBufferPointer,
        into inflated: inout Inflated
    ) throws(Error) -> Int {
        var reader = unsafe BitReader(bytes)
        var isFinal = false
        while !isFinal {
            isFinal = try decodeBlock(from: &reader, into: &inflated)
        }
        reader.alignToByte()
        return reader.position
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
