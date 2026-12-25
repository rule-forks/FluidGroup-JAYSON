import Foundation

enum Document {
    static var causes: [(name: String, without: (Data) -> Data)] {
        [("a document that is null", withoutNull)]
    }

    static func withoutNull(_ data: Data) -> Data {
        let object = try? JSONSerialization.jsonObject(with: data, options: .allowFragments)
        return object is NSNull ? Data("0".utf8) : data
    }

    static func shown(_ data: Data) -> String {
        let text = String(decoding: data.prefix(400), as: UTF8.self).debugDescription
        let octets = data.prefix(200).map { String($0) }.joined(separator: " ")
        return text + " " + octets
    }

    static func make(_ random: inout Random) -> Data {
        var text = value(&random, depth: 0)
        if random.chance(8) { text = random.pick(["\u{FEFF}", " ", "\n", "\t", "\r\n"]) + text }
        if random.chance(8) { text += random.pick([" ", "\n", "x", ",", "]", "}", "\0"]) }
        if random.chance(6) {
            let encoding: String.Encoding = random.pick([.utf16, .utf16LittleEndian, .utf16BigEndian, .utf32])
            return text.data(using: encoding) ?? Data(text.utf8)
        }
        var octets = Array(text.utf8)
        if random.chance(20), !octets.isEmpty {
            let index = random.number(0...(octets.count - 1))
            switch random.number(0...3) {
            case 0: octets.remove(at: index)
            case 1: octets.insert(random.pick(Array("{}[],:\"\\0123456789eE+-. tn".utf8)), at: index)
            case 2: octets[index] = random.pick([0, 1, 0x1F, 0x7F, 0x80, 0xC0, 0xED, 0xFF] as [UInt8])
            default: octets.removeSubrange(index...)
            }
        }
        return Data(octets)
    }

    static func value(_ random: inout Random, depth: Int) -> String {
        switch random.number(0...(depth > 3 ? 3 : 5)) {
        case 0: return random.pick(["null", "true", "false"])
        case 1: return number(&random)
        case 2, 3: return string(&random)
        case 4:
            let items = (0..<random.number(0...4)).map { _ in value(&random, depth: depth + 1) }
            return "[" + joined(items, &random) + "]"
        default:
            let members = (0..<random.number(0...4)).map { _ in
                key(&random) + ":" + value(&random, depth: depth + 1)
            }
            return "{" + joined(members, &random) + "}"
        }
    }

    static func joined(_ items: [String], _ random: inout Random) -> String {
        let text = items.joined(separator: random.pick([",", ", ", ",\n  "]))
        return !items.isEmpty && random.chance(4) ? text + "," : text
    }

    // A key never holds the decomposed é: Foundation finds it under the composed one in some processes only,
    // also in JAYSON 3.3.0 alone, so no two runs could be compared.
    static func key(_ random: inout Random) -> String {
        let key =
            random.chance(70)
            ? random.pick([#""a""#, #""b""#, #""c""#, #""url""#, #""a.b""#, #""é""#, #""é.a""#, #""""#, #""id""#])
            : string(&random)
        return key.replacingOccurrences(of: "e\u{301}", with: "é")
    }

    static func string(_ random: inout Random) -> String {
        var text = "\""
        for _ in 0..<random.number(0...8) {
            text += random.pick([
                "a", "B", " ", "7", ".", "/", "é", "e\u{301}", "😀", "\u{2028}", "\u{7F}", #"\n"#, #"\""#, #"\\"#, #"\/"#,
                #"\u0000"#, #"\u00e9"#, #"\ud83d\ude00"#, "http://example.com/", "true",
            ])
        }
        if random.chance(2) { text += random.pick([#"\ud800"#, #"\udc00"#, #"\x"#, "\t", "\n"]) }
        return text + "\""
    }

    static func number(_ random: inout Random) -> String {
        if random.chance(30) {
            return random.pick([
                "0", "-0", "1", "-1", "0.0", "-0.0", "1.0", "0.1", "1e2", "1E+2", "1e22", "1e23", "1e400", "1e-400",
                "5e-324", "127", "128", "255", "256", "32768", "65536", "2147483648", "4294967296",
                "9007199254740993", "9223372036854775807", "9223372036854775808", "18446744073709551615",
                "18446744073709551616", "-9223372036854775808", "01", "+1", ".5", "1.", "NaN", "Infinity",
            ])
        }
        var text = random.chance(30) ? "-" : ""
        text += String(random.number(0...9))
        if !text.hasSuffix("0") {
            for _ in 0..<random.number(0...19) { text += String(random.number(0...9)) }
        }
        if random.chance(30) {
            text += "."
            for _ in 0..<random.number(1...19) { text += String(random.number(0...9)) }
        }
        if random.chance(20) {
            text += random.pick(["e", "E"]) + random.pick(["", "+", "-"]) + String(random.number(0...320))
        }
        return text
    }
}
