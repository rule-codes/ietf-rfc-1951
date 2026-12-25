extension IETF.RFC.`1951` {

    static func encodeLengthCode(_ length: Int) -> (code: Int, extra: Int, extraBits: Int) {
        guard length >= 3, length <= 258 else {
            return (285, 0, 0)
        }
        let index = lengthCode(length) - 257
        return (257 + index, length - lengthBase[index], lengthExtraBits[index])
    }

    static func encodeDistanceCode(
        _ distance: Int
    ) -> (code: Int, extra: Int, extraBits: Int) {
        let index = distanceCode(distance)
        return (index, distance - distanceBase[index], distanceExtraBits[index])
    }

    @inline(__always)
    static func lengthCode(_ length: Int) -> Int {
        257 + Int(lengthCodeIndex[length])
    }

    @inline(__always)
    static func distanceCode(_ distance: Int) -> Int {
        if distance >= 1, distance <= 256 {
            Int(distanceCodeIndex[distance - 1])
        } else if distance > 256, distance <= 32768 {
            Int(distanceCodeIndex[256 + ((distance - 1) >> 7)])
        } else {
            29
        }
    }

    private static func indices(in base: [Int], for values: [Int]) -> [UInt8] {
        var result: [UInt8] = []
        result.reserveCapacity(values.count)
        var position = 0
        for value in values {
            while position + 1 < base.count, base[position + 1] <= value {
                position += 1
            }
            result.append(UInt8(base[position] <= value ? position : 0))
        }
        return result
    }

    static let lengthCodeIndex: [UInt8] = indices(in: lengthBase, for: Array(0...258))

    static let distanceCodeIndex: [UInt8] = indices(
        in: distanceBase,
        for: Array(1...256) + (0..<256).map { ($0 << 7) + 1 }
    )
}
