extension IETF.RFC.`1951`.Inflated {

    @safe
    struct Tail {
        private let base: UnsafeMutableRawPointer
        private let limit: Int
        private(set) var count: Int
        let reach: Int

        init(_ base: UnsafeMutableRawPointer, limit: Int, count: Int, reach: Int) {
            unsafe self.base = base
            self.limit = limit
            self.count = count
            self.reach = reach
        }
    }
}

extension IETF.RFC.`1951`.Inflated.Tail {

    @inline(__always)
    var room: Int { limit &- count }

    @inline(__always)
    mutating func append(_ byte: UInt8) {
        unsafe base.storeBytes(of: byte, toByteOffset: count, as: UInt8.self)
        count &+= 1
    }

    mutating func append(_ source: UnsafeRawBufferPointer) {
        guard let start = source.baseAddress else { return }
        unsafe (base + count).copyMemory(from: start, byteCount: source.count)
        count &+= source.count
    }

    @inline(__always)
    mutating func copy(distance: Int, length: Int) {
        let destination = unsafe base + count
        let source = unsafe destination - distance
        if distance >= 8 {
            var offset = 0
            repeat {
                let word = unsafe (source + offset).loadUnaligned(as: UInt64.self)
                unsafe (destination + offset).storeBytes(of: word, as: UInt64.self)
                offset &+= 8
            } while offset < length
        } else if distance == 1 {
            let word = UInt64(unsafe source.load(as: UInt8.self)) &* 0x0101_0101_0101_0101
            var offset = 0
            repeat {
                unsafe (destination + offset).storeBytes(of: word, as: UInt64.self)
                offset &+= 8
            } while offset < length
        } else {
            var offset = 0
            repeat {
                let byte = unsafe (source + offset).load(as: UInt8.self)
                unsafe (destination + offset).storeBytes(of: byte, as: UInt8.self)
                offset &+= 1
            } while offset < length
        }
        count &+= length
    }
}
