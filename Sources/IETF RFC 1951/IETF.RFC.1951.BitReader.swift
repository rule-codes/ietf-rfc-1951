extension IETF.RFC.`1951` {

    @safe
    struct BitReader {
        private let bytes: UnsafeRawBufferPointer
        private(set) var position: Int = 0
        private(set) var held: Held

        init(_ bytes: UnsafeRawBufferPointer, held: Held = Held()) {
            unsafe self.bytes = bytes
            self.held = held
        }
    }
}

extension IETF.RFC.`1951`.BitReader {

    @inline(__always)
    var buffer: UInt64 { held.buffer }

    @inline(__always)
    var available: Int { held.available }

    @inline(__always)
    mutating func refill() {
        guard available <= 56 else { return }
        if unsafe position &+ 8 <= bytes.count {
            let word = unsafe bytes.loadUnaligned(fromByteOffset: position, as: UInt64.self)
            held.buffer |= UInt64(littleEndian: word) &<< UInt64(truncatingIfNeeded: available)
            position &+= (63 &- available) &>> 3
            held.available |= 56
        } else {
            while available <= 56, unsafe position < bytes.count {
                held.buffer |= UInt64(unsafe bytes[position]) &<< UInt64(truncatingIfNeeded: available)
                position &+= 1
                held.available &+= 8
            }
        }
    }

    @inline(__always)
    mutating func consume(_ count: Int) {
        held.buffer &>>= UInt64(truncatingIfNeeded: count)
        held.available &-= count
    }

    @inline(__always)
    mutating func take(_ count: Int) -> UInt32? {
        guard count <= available else { return nil }
        let value = UInt32(truncatingIfNeeded: buffer & ((1 &<< UInt64(truncatingIfNeeded: count)) &- 1))
        consume(count)
        return value
    }

    func known(_ count: Int) -> UInt32 {
        UInt32(truncatingIfNeeded: buffer & ((1 &<< UInt64(truncatingIfNeeded: count)) &- 1))
    }

    mutating func alignToByte() {
        consume(available & 7)
    }

    mutating func giveBack() {
        let whole = min(available >> 3, position)
        position &-= whole
        held.available &-= whole &<< 3
        held.buffer &= (1 &<< UInt64(truncatingIfNeeded: available)) &- 1
    }

    mutating func rewind() {
        giveBack()
        held = Held()
    }

    mutating func copy(maximum count: Int, into inflated: inout IETF.RFC.`1951`.Inflated.Tail) -> Int {
        let taken = unsafe min(count, bytes.count &- position, max(inflated.room, 0))
        unsafe inflated.append(UnsafeRawBufferPointer(rebasing: bytes[position..<(position &+ taken)]))
        position &+= taken
        return taken
    }
}
