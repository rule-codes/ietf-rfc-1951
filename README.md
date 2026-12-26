# ietf-rfc-1951

Use this package when you need to compress or decompress raw DEFLATE data, as found inside ZIP entries.

Class: standard.

Licence: AGPL 3.0 only, or the [commercial licence](https://rule.codes/licence), from €1,000 a year.

## Install

- `.package(url: "https://github.com/rule-codes/ietf-rfc-1951", branch: "main")`
- `.product(name: "IETF RFC 1951", package: "ietf-rfc-1951")`

Module `Either` here has the same name as the one of pointfreeco/swift-prelude; to use both, write:

`.product(name: "Either", package: "swift-prelude", moduleAliases: ["Either": "PointFreeEither"])`

Module `Lazy` here has the same name as the one of guillermomuntaner/Burritos; to use both, write:

`.product(name: "Burritos", package: "Burritos", moduleAliases: ["Lazy": "BurritosLazy"])`

Module `Storage` here has the same name as the one of supabase/supabase-swift; to use both, write:

`.product(name: "Storage", package: "supabase-swift", moduleAliases: ["Storage": "SupabaseStorage"])`

Module `Tagged` here has the same name as the one of pointfreeco/swift-tagged; to use both, write:

`.product(name: "Tagged", package: "swift-tagged", moduleAliases: ["Tagged": "PointFreeTagged"])`

## Products

- `IETF RFC 1951` (library)

## Platforms

- macOS 27
- iOS 27
- tvOS 27
- watchOS 27
- visionOS 27

## Interface

### IETF_RFC_1951

- `IETF.RFC.1951` (enum)
- `IETF.RFC.1951.Compressor` (struct)
- `IETF.RFC.1951.Decompressor` (struct)
- `IETF.RFC.1951.Decompressor.Status` (enum)
- `IETF.RFC.1951.Error` (enum)
- `IETF.RFC.1951.Level` (enum)
- `IETF.RFC.1951.Window` (struct)
