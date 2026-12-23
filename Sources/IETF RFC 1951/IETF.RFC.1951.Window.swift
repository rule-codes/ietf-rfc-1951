extension IETF.RFC.`1951` {

    public struct Window: Hashable, Sendable {

        public let bits: UInt8

        public init(bits: UInt8) throws(Error) {
            guard (Self.smallest.bits...Self.largest.bits).contains(bits) else {
                throw .invalidWindow(bits)
            }
            self.bits = bits
        }

        private init(known bits: UInt8) {
            self.bits = bits
        }
    }
}

extension IETF.RFC.`1951`.Window {

    public static let smallest = Self(known: 8)

    public static let largest = Self(known: 15)

    var size: Int { 1 << Int(bits) }
}

extension IETF.RFC.`1951`.Window: Comparable {
    public static func < (left: Self, right: Self) -> Bool { left.bits < right.bits }
}
