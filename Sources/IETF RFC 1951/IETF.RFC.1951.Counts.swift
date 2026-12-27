internal import Huffman

extension IETF.RFC.`1951` {

    struct Counts {

        private let literals: [UInt64]
        private let distances: [UInt64]
        private let extraBits: Int
        private let bytes: Int
        let fixedSize: Int
        let codes: DynamicCodes?

        init(literals: [UInt64], distances: [UInt64], bytes: Int) {
            self.literals = literals
            self.distances = distances
            self.bytes = bytes
            let extraBits =
                zip(literals.dropFirst(257), lengthExtraBits).reduce(0) { $0 &+ Int(truncatingIfNeeded: $1.0) &* $1.1 }
                &+ zip(distances, distanceExtraBits).reduce(0) { $0 &+ Int(truncatingIfNeeded: $1.0) &* $1.1 }
            let fixedSize = 3 &+ extraBits &+ fixedLiteralBook.cost(literals) &+ fixedDistanceBook.cost(distances)
            let leastSize = 3 &+ extraBits &+ Self.leastSize(literals: literals, distances: distances)
            codes = leastSize > fixedSize ? nil : Self.codes(literals: literals, distances: distances)
            self.extraBits = extraBits
            self.fixedSize = fixedSize
        }
    }
}

extension IETF.RFC.`1951`.Counts {

    init(_ tokens: [IETF.RFC.`1951`.LZ77Token], bytes: Int) {
        var literals = [UInt64](repeating: 0, count: 286)
        var distances = [UInt64](repeating: 0, count: 30)
        for token in tokens {
            switch token.value {
            case .literal(let byte):
                literals[Int(byte.underlying)] &+= 1

            case .reference(let length, let distance):
                literals[IETF.RFC.`1951`.lengthCode(length)] &+= 1
                distances[IETF.RFC.`1951`.distanceCode(distance)] &+= 1
            }
        }
        literals[256] = 1
        self.init(literals: literals, distances: distances, bytes: bytes)
    }

    private static func codes(literals: [UInt64], distances: [UInt64]) -> IETF.RFC.`1951`.DynamicCodes? {
        do throws(Huffman.Error) {
            return try IETF.RFC.`1951`.DynamicCodes(literals: literals, distances: distances)
        } catch {
            return nil
        }
    }

    func joined(with next: Self) -> Self {
        var literals = zip(literals, next.literals).map { $0 &+ $1 }
        literals[256] = 1
        return Self(
            literals: literals,
            distances: zip(distances, next.distances).map { $0 &+ $1 },
            bytes: bytes &+ next.bytes
        )
    }

    var isStored: Bool { storedSize(phase: 0) < codedSize }

    func size(phase: Int) -> Int {
        min(storedSize(phase: phase), codedSize)
    }

    private var codedSize: Int { min(fixedSize, dynamicSize ?? fixedSize) }

    private func storedSize(phase: Int) -> Int {
        let largest = IETF.RFC.`1951`.maxStoredBlockSize
        let pieces = max(1, (bytes &+ largest &- 1) / largest)
        return 3 &+ (13 &- phase) % 8 &+ 8 &* (pieces &- 1) &+ 32 &* pieces &+ 8 &* bytes
    }

    var dynamicSize: Int? {
        codes.map { 3 &+ extraBits &+ $0.size &+ $0.literals.cost(literals) &+ $0.distances.cost(distances) }
    }

    static func leastSize(literals: [UInt64], distances: [UInt64]) -> Int {
        var size = literals.reduce(0) { $0 &+ Int(truncatingIfNeeded: $1) } &+ distances.reduce(0) { $0 &+ Int(truncatingIfNeeded: $1) }
        var used = 0
        var unused = 0
        var wasUsed = false
        for count in literals {
            if count == 0 {
                unused &+= 1
                wasUsed = false
            } else {
                size &+= unused >= 11 ? 8 : unused >= 3 ? 4 : unused
                size &+= wasUsed ? 0 : 1
                used &+= 1
                unused = 0
                wasUsed = true
            }
        }
        let shortest = max(1, Int.bitWidth - 1 - used.leadingZeroBitCount)
        let runCount = IETF.RFC.`1951`.codeLengthOrder.count + 1 - 2 * shortest
        return 14 &+ 3 &* runCount &+ size
    }
}
