import Byte
import Testing

@testable import IETF_RFC_1951

@Suite struct `IETF.RFC.1951.Error Tests` {
    @Test(
        arguments: [
            (.empty, "Input data is empty"),
            (.invalidBlockType(Byte(3)), "Invalid block type: \(Byte(3)) (must be 0, 1, or 2)"),
            (.invalidStoredBlockLength, "Stored block length validation failed (LEN != ~NLEN)"),
            (.invalidHuffmanCode, "Invalid or incomplete Huffman code"),
            (.invalidDistance, "Invalid back-reference distance (zero)"),
            (.distanceTooFar, "Back-reference points before start of output"),
            (.unexpectedEndOfInput, "Unexpected end of input stream"),
            (.invalidCodeLengthCodes, "Invalid code length code lengths"),
            (.invalidLiteralLengthTree, "Invalid literal/length Huffman tree"),
            (.invalidDistanceTree, "Invalid distance Huffman tree"),
            (.invalidLengthCode(286), "Invalid length code: 286"),
            (.invalidDistanceCode(30), "Invalid distance code: 30"),
            (.invalidWindow(7), "Invalid window: 2 to the power 7 bytes (must be 8 to 15)"),
            (.distanceBeyondWindow, "Back-reference points beyond the accepted window"),
        ] as [(IETF.RFC.`1951`.Error, String)]
    )
    func `each refusal says what is wrong with the stream`(refusal: IETF.RFC.`1951`.Error, text: String) {
        #expect(refusal.description == text)
    }
}
