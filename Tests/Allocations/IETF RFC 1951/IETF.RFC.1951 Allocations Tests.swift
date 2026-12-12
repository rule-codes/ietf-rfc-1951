#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import IETF_RFC_1951
    import Testing

    extension Allocations {
        static let text: [Byte] = Swift.Array("hello, hello, hello".utf8).map { Byte($0) }
        static let deflated: [Byte] = IETF.RFC.`1951`.compress(text)

        @Test
        func `compress and decompress`() {
            Self.record("IETF.RFC.`1951`.compress(_:level:)", expected: 5) {
                Benchmark.consume(IETF.RFC.`1951`.compress(Self.text, level: .fast))
            }
            Self.record("IETF.RFC.`1951`.compress(_:into:level:)", expected: 5) {
                var output: [Byte] = []
                IETF.RFC.`1951`.compress(Self.text, into: &output, level: .fast)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.compressRaw(_:level:)", expected: 5) {
                Benchmark.consume(IETF.RFC.`1951`.compressRaw(Self.text, level: .fast))
            }
            Self.record("IETF.RFC.`1951`.compressRaw(_:into:level:)", expected: 5) {
                var output: [Byte] = []
                IETF.RFC.`1951`.compressRaw(Self.text, into: &output, level: .fast)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.decompress(_:)", expected: 3) {
                Benchmark.consume(try? IETF.RFC.`1951`.decompress(Self.deflated))
            }
            Self.record("IETF.RFC.`1951`.decompress(_:into:)", expected: 3) {
                var output: [Byte] = []
                try? IETF.RFC.`1951`.decompress(Self.deflated, into: &output)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.decompressRaw(_:)", expected: 3) {
                Benchmark.consume(try? IETF.RFC.`1951`.decompressRaw(Self.deflated))
            }
            Self.record("IETF.RFC.`1951`.decompressRaw(_:into:)", expected: 3) {
                var output: [Byte] = []
                try? IETF.RFC.`1951`.decompressRaw(Self.deflated, into: &output)
                Benchmark.consume(output)
            }
        }
    }
#endif
