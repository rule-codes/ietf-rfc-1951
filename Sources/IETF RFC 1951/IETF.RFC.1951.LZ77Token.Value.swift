internal import Byte

extension IETF.RFC.`1951`.LZ77Token {

    enum Value {

        case literal(Byte)

        case reference(length: Int, distance: Int)
    }
}
