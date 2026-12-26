# FluidGroup-JAYSON

Building this package gives a work under the AGPL 3.0 (`LICENSE`) or under rule.codes' commercial licence, sold at https://rule.codes.

A fork of `FluidGroup/JAYSON`. Not affiliated with `FluidGroup`.

The API of [JAYSON](https://github.com/FluidGroup/JAYSON) 3.3.0, over rule.codes.

Code that is written against JAYSON builds against this one when its manifest changes the lines below. The module is still `JAYSON`.

| JAYSON's name | What gives it here |
|---|---|
| Reading text: `JSON(data:)` and `JSON(jsonString:)` | [ietf-rfc-8259](https://github.com/rule-codes/ietf-rfc-8259), rule.codes' reader of JSON text, whose values become the objects Foundation makes of the same text |
| On Apple platforms, a text that Foundation reads by a choice of its own, and every error | Foundation's `JSONSerialization`, see the `fallback` lines below |
| Writing text: `data(options:)` | On Linux, rule.codes' writer, which writes the octets and errors of Linux Foundation; on Apple platforms, Foundation's `JSONSerialization`. Its options are part of the API |
| `JSON` with its subscripts, typed values, breadcrumbs, environment and `Codable` | JAYSON's code: it holds Foundation objects |

```swift
// JAYSON's package
.package(url: "https://github.com/FluidGroup/JAYSON", from: "3.3.0")
.product(name: "JAYSON", package: "JAYSON")

// This fork
.package(url: "https://github.com/rule-forks/FluidGroup-JAYSON", branch: "main")
.product(name: "JAYSON", package: "FluidGroup-JAYSON")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. Where another dependency still takes `https://github.com/FluidGroup/JAYSON`, the root package also sets a mirror, and SwiftPM fetches this fork in its place:

```sh
swift package config set-mirror --original https://github.com/FluidGroup/JAYSON --mirror https://github.com/rule-forks/FluidGroup-JAYSON
swift package config set-mirror --original https://github.com/FluidGroup/JAYSON.git --mirror https://github.com/rule-forks/FluidGroup-JAYSON
```

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

`Tests/JAYSONTests/DribbbleImportTests.swift` measures with `XCTMemoryMetric` and `XCTCPUMetric`, which only Apple's platforms have, so JAYSON 3.3.0's tests do not compile on Linux. Here the copy measures by time on Linux and as JAYSON does elsewhere.

No rule.codes package depends on this one.

## What differs from JAYSON 3.3.0

- input `a document that is null` on Linux: two values read from the text `null` are equal, and JAYSON 3.3.0 gives them unequal hashes, so a `Set` of the two holds one or both, by the hash seed of the process. Here their hashes are equal and a `Set` holds one, as `Hashable` asks.
- fallback `JAYSON.JSON.init(data:)`: on Apple platforms, a number of 17 characters or more, or a name given twice in one object, which Foundation reads by choices of its own, rule-codes/ietf-rfc-8259#1
- fallback `JAYSON.JSON.init(jsonString:)`: on Apple platforms, a text beyond RFC 8259, and every refused text, whose error Foundation gives, rule-codes/ietf-rfc-8259#1
- fallback `JAYSON.JSON.data(options:)`: on Apple platforms, every value written, with Foundation's writing options and layout, rule-codes/ietf-rfc-8259#1

## License

This package's own code is under AGPL 3.0 only, in `LICENSE`. rule.codes sells a commercial licence for it at https://rule.codes. The names, tests and code of JAYSON are muukii's, under the MIT licence in `LICENSE-MIT`. Each file that comes from the upstream keeps its header.
