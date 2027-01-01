internal import Huffman

extension IETF.RFC.`1951`.Trees {

    struct Room {

        private var free = 1 << 15
        private var used = 0
        private var unread: Int

        init(unread: Int) {
            self.unread = unread
        }
    }
}

extension IETF.RFC.`1951`.Trees.Room {

    mutating func take(_ length: Huffman.Length) {
        unread &-= 1
        guard length > 0 else { return }
        free &-= 1 << (15 &- Int(length.bits))
        used &+= 1
    }

    var canBeFilled: Bool { free >= 0 && free.nonzeroBitCount <= unread }

    var isOneBit: Bool { unread == 0 && used == 1 && free == 1 << 14 }

    var isUnused: Bool { unread == 0 && used == 0 }
}
