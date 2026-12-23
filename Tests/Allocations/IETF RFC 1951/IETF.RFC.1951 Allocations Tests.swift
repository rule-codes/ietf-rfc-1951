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
            Self.record("IETF.RFC.`1951`.compress(_:level:window:)", expected: 93) {
                Benchmark.consume(IETF.RFC.`1951`.compress(Self.text, level: .fast))
            }
            Self.record("IETF.RFC.`1951`.compress(_:into:level:window:)", expected: 93) {
                var output: [Byte] = []
                IETF.RFC.`1951`.compress(Self.text, into: &output, level: .fast)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.decompress(_:window:)", expected: 2) {
                do throws(IETF.RFC.`1951`.Error) {
                    Benchmark.consume(try IETF.RFC.`1951`.decompress(Self.deflated))
                } catch {
                    Benchmark.consume(error)
                }
            }
            Self.record("IETF.RFC.`1951`.decompress(_:into:window:)", expected: 2) {
                var output: [Byte] = []
                do throws(IETF.RFC.`1951`.Error) {
                    try IETF.RFC.`1951`.decompress(Self.deflated, into: &output)
                } catch {
                    Benchmark.consume(error)
                }
                Benchmark.consume(output)
            }
        }

        @Test
        func `compress and decompress in pieces`() {
            Self.record("IETF.RFC.`1951`.Compressor.update(_:into:)", expected: 1) {
                var compressor = IETF.RFC.`1951`.Compressor(level: .fast)
                var output: [Byte] = []
                compressor.update(Self.text, into: &output)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.Compressor.flush(into:)", expected: 95) {
                var compressor = IETF.RFC.`1951`.Compressor(level: .fast)
                var output: [Byte] = []
                compressor.update(Self.text, into: &output)
                compressor.flush(into: &output)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.Compressor.finish(into:)", expected: 93) {
                var compressor = IETF.RFC.`1951`.Compressor(level: .fast)
                var output: [Byte] = []
                compressor.update(Self.text, into: &output)
                compressor.finish(into: &output)
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.Compressor.init(level:window:dictionary:)", expected: 0) {
                Benchmark.consume(IETF.RFC.`1951`.Compressor(level: .fast, dictionary: Self.text))
            }
            Self.record("IETF.RFC.`1951`.Decompressor.update(_:into:)", expected: 3) {
                var decompressor = IETF.RFC.`1951`.Decompressor()
                var output: [Byte] = []
                do throws(IETF.RFC.`1951`.Error) {
                    for byte in Self.deflated { try decompressor.update(CollectionOfOne(byte), into: &output) }
                } catch {
                    Benchmark.consume(error)
                }
                Benchmark.consume(output)
            }
            Self.record("IETF.RFC.`1951`.Decompressor.init(window:dictionary:)", expected: 1) {
                Benchmark.consume(IETF.RFC.`1951`.Decompressor(dictionary: Self.text))
            }
        }
    }
#endif
