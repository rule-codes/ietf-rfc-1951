extension IETF.RFC.`1951` {

    enum BlockType: UInt8 {

        case stored = 0

        case fixedHuffman = 1

        case dynamicHuffman = 2

        case reserved = 3
    }

    static var maxStoredBlockSize: Int { 65535 }
}
