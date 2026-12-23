internal import Byte

extension IETF.RFC.`1951` {

    struct LZ77Token {

        private let bits: UInt32
    }
}

extension IETF.RFC.`1951`.LZ77Token {

    @inline(__always)
    static func literal(_ byte: Byte) -> Self {
        Self(bits: UInt32(byte.underlying))
    }

    @inline(__always)
    static func reference(length: Int, distance: Int) -> Self {
        Self(bits: UInt32(truncatingIfNeeded: distance) &<< 16 | UInt32(truncatingIfNeeded: length))
    }

    @inline(__always)
    var value: Value {
        let distance = Int(bits &>> 16)
        return distance == 0
            ? .literal(Byte(UInt8(truncatingIfNeeded: bits)))
            : .reference(length: Int(bits & 0xFFFF), distance: distance)
    }
}
