internal import Huffman

extension IETF.RFC.`1951` {

    struct DynamicCodes {

        let literals: Codebook
        let distances: Codebook
        private let literalCount: Int
        private let distanceCount: Int
        private let runs: [LengthRun]
        private let runBook: Codebook
        private let runCount: Int

        init(literals: [UInt64], distances: [UInt64]) throws(Huffman.Error) {
            let literalLengths = try Huffman.Lengths(frequencies: literals, limit: 15)
            let distanceLengths = try Huffman.Lengths(frequencies: distances, limit: 15)
            literalCount = max(257, Self.count(through: literalLengths.values.lastIndex { $0 > 0 }))
            distanceCount = max(1, Self.count(through: distanceLengths.values.lastIndex { $0 > 0 }))
            runs = LengthRun.runs(of: Array(literalLengths.values.prefix(literalCount) + distanceLengths.values.prefix(distanceCount)))
            var frequencies = [UInt64](repeating: 0, count: codeLengthOrder.count)
            for run in runs { frequencies[run.symbol] &+= 1 }
            let runLengths = try Huffman.Lengths(frequencies: frequencies, limit: 7)
            runCount = max(4, Self.count(through: codeLengthOrder.lastIndex { runLengths.values[$0] > 0 }))
            runBook = try Codebook(runLengths)
            self.literals = try Codebook(literalLengths)
            self.distances = try Codebook(distanceLengths)
        }
    }
}

extension IETF.RFC.`1951`.DynamicCodes {

    private static func count(through last: Int?) -> Int {
        (last ?? 0) &+ 1
    }

    var size: Int {
        14 &+ 3 &* runCount &+ runs.reduce(0) { $0 &+ Int(word($1.symbol) >> 16) &+ $1.extraBits }
    }

    private func word(_ symbol: Int) -> UInt32 { runBook.words[symbol] }

    func write(into writer: inout IETF.RFC.`1951`.BitWriter) {
        writer.writeBits(UInt32(truncatingIfNeeded: literalCount &- 257), count: 5)
        writer.writeBits(UInt32(truncatingIfNeeded: distanceCount &- 1), count: 5)
        writer.writeBits(UInt32(truncatingIfNeeded: runCount &- 4), count: 4)
        for symbol in IETF.RFC.`1951`.codeLengthOrder.prefix(runCount) {
            writer.writeBits(word(symbol) >> 16, count: 3)
        }
        for run in runs {
            writer.writeCode(word(run.symbol))
            writer.writeBits(UInt32(truncatingIfNeeded: run.extra), count: run.extraBits)
        }
    }
}
