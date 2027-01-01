internal import Huffman

extension IETF.RFC.`1951` {

    struct LengthRun {

        let symbol: Int
        let extra: Int
        let extraBits: Int
    }
}

extension IETF.RFC.`1951`.LengthRun {

    static func runs(of lengths: [Huffman.Length]) -> [Self] {
        var runs: [Self] = []
        runs.reserveCapacity(lengths.count)
        var rest = lengths[...]
        while let value = rest.first {
            var count = rest.prefix { $0 == value }.count
            rest = rest.dropFirst(count)
            if value == 0 {
                while count >= 11 {
                    let taken = min(count, 138)
                    runs.append(Self(symbol: 18, extra: taken &- 11, extraBits: 7))
                    count &-= taken
                }
                if count >= 3 {
                    runs.append(Self(symbol: 17, extra: count &- 3, extraBits: 3))
                    count = 0
                }
            } else {
                runs.append(Self(symbol: Int(value.bits), extra: 0, extraBits: 0))
                count &-= 1
                while count >= 3 {
                    let taken = min(count, 6)
                    runs.append(Self(symbol: 16, extra: taken &- 3, extraBits: 2))
                    count &-= taken
                }
            }
            runs.append(contentsOf: repeatElement(Self(symbol: Int(value.bits), extra: 0, extraBits: 0), count: count))
        }
        return runs
    }
}
