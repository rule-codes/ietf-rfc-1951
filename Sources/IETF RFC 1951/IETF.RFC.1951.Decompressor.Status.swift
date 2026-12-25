extension IETF.RFC.`1951`.Decompressor {

    public enum Status: Hashable, Sendable {

        case needsInput

        case outputWaiting

        case finished
    }
}
