extension IETF.RFC.`1951` {

    static let kindShift: UInt32 = 25

    static let kindLiteral: UInt32 = 0

    static let kindLengthOrDistance: UInt32 = 1

    static let kindEnd: UInt32 = 2

    static let kindInvalid: UInt32 = 3

    static let extraShift: UInt32 = 21

    static func literalLengthPayload(_ symbol: UInt16) -> UInt32 {
        if symbol < 256 {
            return UInt32(symbol)
        }
        if symbol == 256 {
            return kindEnd << kindShift
        }
        let index = Int(symbol) - 257
        guard index < lengthBase.count else {
            return kindInvalid << kindShift | UInt32(symbol)
        }
        return kindLengthOrDistance << kindShift | UInt32(truncatingIfNeeded: lengthExtraBits[index]) << extraShift
            | UInt32(truncatingIfNeeded: lengthBase[index])
    }

    static func distancePayload(_ symbol: UInt16) -> UInt32 {
        let index = Int(symbol)
        guard index < distanceBase.count else {
            return kindInvalid << kindShift | UInt32(symbol)
        }
        return kindLengthOrDistance << kindShift | UInt32(truncatingIfNeeded: distanceExtraBits[index]) << extraShift
            | UInt32(truncatingIfNeeded: distanceBase[index])
    }
}

extension IETF.RFC.`1951` {

    static let lengthBase: [Int] = [
        3, 4, 5, 6, 7, 8, 9, 10,
        11, 13, 15, 17,
        19, 23, 27, 31,
        35, 43, 51, 59,
        67, 83, 99, 115,
        131, 163, 195, 227,
        258,
    ]

    static let lengthExtraBits: [Int] = [
        0, 0, 0, 0, 0, 0, 0, 0,
        1, 1, 1, 1,
        2, 2, 2, 2,
        3, 3, 3, 3,
        4, 4, 4, 4,
        5, 5, 5, 5,
        0,
    ]

    static let distanceBase: [Int] = [
        1, 2, 3, 4, 5, 7, 9, 13,
        17, 25, 33, 49, 65, 97, 129, 193,
        257, 385, 513, 769, 1025, 1537, 2049, 3073,
        4097, 6145, 8193, 12289, 16385, 24577,
    ]

    static let distanceExtraBits: [Int] = [
        0, 0, 0, 0, 1, 1, 2, 2,
        3, 3, 4, 4, 5, 5, 6, 6,
        7, 7, 8, 8, 9, 9, 10, 10,
        11, 11, 12, 12, 13, 13,
    ]
}
