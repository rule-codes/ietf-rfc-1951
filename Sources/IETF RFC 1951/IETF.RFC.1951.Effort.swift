extension IETF.RFC.`1951` {

    struct Effort {

        let chain: Int
        let good: Int
        let nice: Int
        let lazy: Int
        let near: Int
        let tokens: Int
        let merges: Bool
    }
}

extension IETF.RFC.`1951`.Effort {

    init(_ level: IETF.RFC.`1951`.Level) {
        self =
            switch level {
            case .none, .fast:
                Self(chain: 4, good: 4, nice: 16, lazy: 0, near: 4096, tokens: 1 << 15, merges: false)

            case .balanced:
                Self(chain: 32, good: 8, nice: 128, lazy: 16, near: 4096, tokens: 1 << 14, merges: false)

            case .best:
                Self(chain: 4096, good: 32, nice: 258, lazy: 258, near: 4096, tokens: 1 << 13, merges: true)
            }
    }
}
