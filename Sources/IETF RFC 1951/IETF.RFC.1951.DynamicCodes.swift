extension IETF.RFC.`1951` {

    struct DynamicCodes {

        let literals: Codebook
        let distances: Codebook
        private let literalCount: Int
        private let distanceCount: Int
        private let runs: [LengthRun]
        private let runBook: Codebook
        private let runCount: Int

        init(literals: [UInt64], distances: [UInt64]) {
            let literalLengths = lengths(literals, limit: 15)
            let distanceLengths = lengths(distances, limit: 15)
            literalCount = max(257, literalLengths.lastIndex { $0 > 0 }.map { $0 + 1 } ?? 0)
            distanceCount = max(1, distanceLengths.lastIndex { $0 > 0 }.map { $0 + 1 } ?? 0)
            runs = LengthRun.runs(of: Array(literalLengths.prefix(literalCount) + distanceLengths.prefix(distanceCount)))
            var frequencies = [UInt64](repeating: 0, count: codeLengthOrder.count)
            for run in runs { frequencies[run.symbol] += 1 }
            let runLengths = lengths(frequencies, limit: 7)
            runCount = max(4, codeLengthOrder.lastIndex { runLengths[$0] > 0 }.map { $0 + 1 } ?? 0)
            runBook = Codebook(runLengths)
            self.literals = Codebook(literalLengths)
            self.distances = Codebook(distanceLengths)
        }
    }
}

extension IETF.RFC.`1951`.DynamicCodes {

    var size: Int {
        14 + 3 * runCount + runs.reduce(0) { $0 + Int(runBook.words[$1.symbol] >> 16) + $1.extraBits }
    }

    func write(into writer: inout IETF.RFC.`1951`.BitWriter) {
        writer.writeBits(UInt32(literalCount - 257), count: 5)
        writer.writeBits(UInt32(distanceCount - 1), count: 5)
        writer.writeBits(UInt32(runCount - 4), count: 4)
        for symbol in IETF.RFC.`1951`.codeLengthOrder.prefix(runCount) {
            writer.writeBits(runBook.words[symbol] >> 16, count: 3)
        }
        for run in runs {
            writer.writeCode(runBook.words[run.symbol])
            writer.writeBits(UInt32(run.extra), count: run.extraBits)
        }
    }
}
