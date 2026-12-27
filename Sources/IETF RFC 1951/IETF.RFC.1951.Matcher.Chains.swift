internal import Byte

extension IETF.RFC.`1951`.Matcher {

    @safe
    struct Chains {

        let bytes: UnsafeRawBufferPointer
        let head: UnsafeMutableBufferPointer<UInt32>
        let previous: UnsafeMutableBufferPointer<UInt32>
        let origin: UInt32
        let window: Int
        let effort: IETF.RFC.`1951`.Effort
    }
}

extension IETF.RFC.`1951`.Matcher.Chains {

    typealias Match = (length: Int, distance: Int)

    func learn(_ positions: Range<Int>) {
        for position in positions { insert(position) }
    }

    func encode(
        from start: inout Int,
        resuming resumed: inout Match?,
        upTo limit: IETF.RFC.`1951`.Block.Limit,
        into tokens: inout [IETF.RFC.`1951`.LZ77Token]
    ) {
        var position = start
        var known = resumed
        let end = unsafe min(bytes.count &- limit.lookahead, limit.end)
        while position < end, tokens.count < limit.tokens {
            let match = known ?? find(at: position, longerThan: IETF.RFC.`1951`.Matcher.shortest &- 1)
            known = nil
            insert(position)
            guard match.distance > 0 else {
                tokens.append(.literal(Byte(unsafe bytes[position])))
                position &+= 1
                continue
            }
            if match.length < effort.lazy {
                let next = find(at: position &+ 1, longerThan: match.length)
                if next.distance > 0 {
                    tokens.append(.literal(Byte(unsafe bytes[position])))
                    position &+= 1
                    known = next
                    continue
                }
            }
            tokens.append(.reference(length: match.length, distance: match.distance))
            for offset in 1..<match.length { insert(position &+ offset) }
            position &+= match.length
        }
        start = position
        resumed = known
    }

    @inline(__always)
    private func hash(at position: Int) -> Int {
        let packed =
            UInt32(unsafe bytes[position]) | UInt32(unsafe bytes[position &+ 1]) &<< 8
            | UInt32(unsafe bytes[position &+ 2]) &<< 16
        return unsafe Int((packed &* 2_654_435_761) &>> 16) & (head.count &- 1)
    }

    @inline(__always)
    private func insert(_ position: Int) {
        guard unsafe position &+ 2 < bytes.count else { return }
        let slot = hash(at: position)
        unsafe previous[position & (previous.count &- 1)] = head[slot]
        unsafe head[slot] = origin &+ UInt32(truncatingIfNeeded: position &+ 1)
    }

    @inline(__always)
    private func find(at position: Int, longerThan floor: Int) -> Match {
        let limit = unsafe min(IETF.RFC.`1951`.Matcher.longest, bytes.count &- position)
        var best: Match = (floor, 0)
        guard limit > floor else { return best }
        let farthest = min(window, position)
        let stamp = origin &+ UInt32(truncatingIfNeeded: position &+ 1)
        var stored = unsafe head[hash(at: position)]
        var reached = 0
        var chain = floor >= effort.good ? effort.chain &>> 2 : effort.chain
        while chain > 0, stored != 0 {
            let distance = Int(stamp &- stored)
            guard distance > reached, distance <= farthest else { break }
            let candidate = position &- distance
            if unsafe bytes[candidate &+ best.length] == bytes[position &+ best.length] {
                let length = measure(candidate, position, limit: limit)
                if length > best.length, length > IETF.RFC.`1951`.Matcher.shortest || distance <= effort.near {
                    best = (length, distance)
                    if length >= effort.nice || length == limit { break }
                }
            }
            reached = distance
            stored = unsafe previous[candidate & (previous.count &- 1)]
            chain &-= 1
        }
        return best
    }

    @inline(__always)
    private func measure(_ candidate: Int, _ position: Int, limit: Int) -> Int {
        var length = 0
        while length &+ 8 <= limit {
            let a = unsafe bytes.loadUnaligned(fromByteOffset: candidate &+ length, as: UInt64.self)
            let b = unsafe bytes.loadUnaligned(fromByteOffset: position &+ length, as: UInt64.self)
            let difference = UInt64(littleEndian: a) ^ UInt64(littleEndian: b)
            guard difference == 0 else {
                return length &+ difference.trailingZeroBitCount &>> 3
            }
            length &+= 8
        }
        while unsafe length < limit && bytes[candidate &+ length] == bytes[position &+ length] {
            length &+= 1
        }
        return length
    }
}
