import Byte
import Testing

@testable import IETF_RFC_1951

#if os(Linux) || os(macOS)
    import Zlib_Shims

    @Suite struct `System zlib Tests` {
        private static let inputs = [
            Corpus.text(20_000), Corpus.image(20_000), Corpus.runs(20_000), Corpus.random(3000), Corpus.letters(9000),
            [Byte](utf8: "hello, hello, hello"), [Byte(7)], [],
        ]

        private static func run(
            _ input: [Byte],
            room: Int,
            _ step: (UnsafeMutablePointer<z_stream>) -> Int32
        ) -> [UInt8]? {
            var source = input.map(\.underlying)
            var isDone = false
            let output = source.withUnsafeMutableBufferPointer { source in
                unsafe [UInt8](unsafeUninitializedCapacity: room) { target, count in
                    var stream = unsafe z_stream()
                    unsafe stream.next_in = source.baseAddress
                    unsafe stream.avail_in = UInt32(source.count)
                    unsafe stream.next_out = target.baseAddress
                    unsafe stream.avail_out = UInt32(target.count)
                    isDone = unsafe step(&stream) == Z_STREAM_END && stream.avail_in == 0
                    count = unsafe Int(stream.total_out)
                }
            }
            return isDone ? output : nil
        }

        @Test(arguments: IETF.RFC.`1951`.Level.allCases)
        func `zlib reads all that was given before a flush`(level: IETF.RFC.`1951`.Level) {
            for input in Self.inputs where !input.isEmpty {
                var compressor = IETF.RFC.`1951`.Compressor(level: level)
                var stream: [Byte] = []
                compressor.update(input, into: &stream)
                compressor.flush(into: &stream)
                #expect(Self.inflated(stream + [Byte(3), Byte(0)], bits: 15, room: input.count) == input)
            }
        }

        private static func inflated(_ input: [Byte], bits: UInt8, room: Int) -> [Byte]? {
            unsafe run(input, room: room + 1) { stream in
                let size = unsafe Int32(MemoryLayout<z_stream>.size)
                guard unsafe inflateInit2_(stream, -Int32(bits), ZLIB_VERSION, size) == Z_OK else { return Z_ERRNO }
                defer { unsafe inflateEnd(stream) }
                return unsafe inflate(stream, Z_FINISH)
            }?.map { Byte($0) }
        }

        private static func deflated(_ input: [Byte], level: Int32, strategy: Int32) -> [Byte]? {
            unsafe run(input, room: input.count + 1000) { stream in
                let size = unsafe Int32(MemoryLayout<z_stream>.size)
                guard unsafe deflateInit2_(stream, level, Z_DEFLATED, -15, 8, strategy, ZLIB_VERSION, size) == Z_OK else {
                    return Z_ERRNO
                }
                defer { unsafe deflateEnd(stream) }
                return unsafe deflate(stream, Z_FINISH)
            }?.map { Byte($0) }
        }

        @Test(arguments: IETF.RFC.`1951`.Level.allCases)
        func `zlib reads what each level writes, with each window`(level: IETF.RFC.`1951`.Level) throws {
            for input in Self.inputs {
                for bits in UInt8(8)...15 {
                    let window = try IETF.RFC.`1951`.Window(bits: bits)
                    let stream = IETF.RFC.`1951`.compress(input, level: level, window: window)
                    #expect(Self.inflated(stream, bits: bits, room: input.count) == input)
                }
            }
        }

        @Test func `each form of block that zlib writes is read, to its end`() throws {
            var forms: Set<UInt8> = []
            for input in Self.inputs {
                for (level, strategy) in [(0, Z_DEFAULT_STRATEGY), (1, Z_FIXED), (6, Z_DEFAULT_STRATEGY), (9, Z_DEFAULT_STRATEGY), (6, Z_HUFFMAN_ONLY)] {
                    let stream = try #require(Self.deflated(input, level: Int32(level), strategy: strategy))
                    forms.insert(stream[0].underlying >> 1 & 3)
                    var output: [Byte] = []
                    #expect(try IETF.RFC.`1951`.decompress(stream + [Byte(0)], into: &output) == stream.count)
                    #expect(output == input)
                }
            }
            #expect(forms == [0, 1, 2])
        }
    }
#endif
