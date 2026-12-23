extension IETF.RFC.`1951` {

    struct Counts {

        private let literals: [UInt64]
        private let distances: [UInt64]
        private let extraBits: Int
        private let bytes: Int
        let codes: DynamicCodes

        init(literals: [UInt64], distances: [UInt64], bytes: Int) {
            self.literals = literals
            self.distances = distances
            self.bytes = bytes
            extraBits =
                zip(literals.dropFirst(257), lengthExtraBits).reduce(0) { $0 + Int($1.0) * $1.1 }
                + zip(distances, distanceExtraBits).reduce(0) { $0 + Int($1.0) * $1.1 }
            codes = DynamicCodes(literals: literals, distances: distances)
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
                literals[Int(byte.underlying)] += 1

            case .reference(let length, let distance):
                literals[IETF.RFC.`1951`.encodeLengthCode(length).code] += 1
                distances[IETF.RFC.`1951`.encodeDistanceCode(distance).code] += 1
            }
        }
        literals[256] = 1
        self.init(literals: literals, distances: distances, bytes: bytes)
    }

    func joined(with next: Self) -> Self {
        var literals = zip(literals, next.literals).map { $0 + $1 }
        literals[256] = 1
        return Self(
            literals: literals,
            distances: zip(distances, next.distances).map { $0 + $1 },
            bytes: bytes + next.bytes
        )
    }

    var isStored: Bool { storedSize(phase: 0) < min(fixedSize, dynamicSize) }

    func size(phase: Int) -> Int {
        min(storedSize(phase: phase), fixedSize, dynamicSize)
    }

    private func storedSize(phase: Int) -> Int {
        let largest = IETF.RFC.`1951`.maxStoredBlockSize
        let pieces = max(1, (bytes + largest - 1) / largest)
        return 3 + (13 - phase) % 8 + 8 * (pieces - 1) + 32 * pieces + 8 * bytes
    }

    var fixedSize: Int {
        3 + extraBits + IETF.RFC.`1951`.fixedLiteralBook.cost(literals)
            + IETF.RFC.`1951`.fixedDistanceBook.cost(distances)
    }

    var dynamicSize: Int {
        3 + extraBits + codes.size + codes.literals.cost(literals) + codes.distances.cost(distances)
    }
}
