import Foundation
import JAYSON

private enum RequestKey: JSONEnvironmentKey {
    typealias Value = String
}

enum Reading {
    static var operations: [(name: String, run: (Data) throws -> String)] {
        [
            ("read", read),
            ("read text", readText),
            ("read with an environment", readWithEnvironment),
            ("probe", probe),
            ("write", write),
            ("change", change),
            ("compare", compare),
        ]
    }

    static func read(_ data: Data) throws -> String {
        tree(try JSON(data: data))
    }

    static func readText(_ data: Data) throws -> String {
        tree(try JSON(jsonString: String(decoding: data, as: UTF8.self)))
    }

    static func readWithEnvironment(_ data: Data) throws -> String {
        var environment = JSONEnvironment()
        environment[RequestKey.self] = "request"
        do {
            let json = try JSON(data: data, environment: environment)
            return "\(json.environment[RequestKey.self] as Any) \(leaf(json))"
        } catch {
            return "\(error.environment?[RequestKey.self] as Any) \(failure(error))"
        }
    }

    static func probe(_ data: Data) throws -> String {
        probes(try JSON(data: data))
    }

    static func write(_ data: Data) throws -> String {
        written(try JSON(data: data))
    }

    static func change(_ data: Data) throws -> String {
        changed(try JSON(data: data))
    }

    static func compare(_ data: Data) throws -> String {
        let first = try JSON(data: data)
        let second = try JSON(data: data)
        // Not the count of a `Set` of the two: with unequal hashes it is 1 or 2 by the process's hash seed.
        return "\(first == second) \(first.hashValue == second.hashValue)"
    }

    static func scalars(_ text: String) -> String {
        "\(text.unicodeScalars.map(\.value))"
    }

    static func failure(_ error: any Error) -> String {
        if let error = error as? JSONError {
            switch error {
            case .decodeError(let json, let decodeError):
                let cause = decodeError as NSError
                return "decode \(cause.domain) \(cause.code) \(cause.localizedDescription) at \(json.currentPath())"
            case .notFoundKey(let key, let json): return "key \(scalars(key)) at \(json.currentPath())"
            case .notFoundIndex(let index, let json): return "index \(index) at \(json.currentPath())"
            case .failedToGetString(let json): return "string at \(json.currentPath())"
            case .failedToGetBool(let json): return "bool at \(json.currentPath())"
            case .failedToGetNumber(let json): return "number at \(json.currentPath())"
            case .failedToGetArray(let json): return "array at \(json.currentPath())"
            case .failedToGetDictionary(let json): return "dictionary at \(json.currentPath())"
            case .failedToParseURL(let json): return "url at \(json.currentPath())"
            case .failedToInitializeFromJSONString(let text): return "text \(scalars(text))"
            case .invalidJSONObject: return "invalid object"
            }
        }
        let cause = error as NSError
        return "\(cause.domain) \(cause.code)"
    }

    static func attempt<Value>(_ get: () throws -> Value) -> String {
        do {
            return "\(try get())"
        } catch {
            return failure(error)
        }
    }

    static func number(_ number: NSNumber) -> String {
        "\(number is NSDecimalNumber) \(String(cString: number.objCType)) \(number.stringValue)"
    }

    static func leaf(_ json: JSON) -> String {
        [
            json.sourceType.description,
            "\(json.isNull)\(json.isBool)\(json.isNumber)\(json.isArray)\(json.isDictionary)",
            json.number.map(number) ?? "-",
            json.string.map(scalars) ?? "-",
            "\(json.bool as Any) \(json.int as Any) \(json.uInt as Any) \(json.int8 as Any) \(json.uInt8 as Any)",
            "\(json.int16 as Any) \(json.uInt16 as Any) \(json.int32 as Any) \(json.uInt32 as Any)",
            "\(json.int64 as Any) \(json.uInt64 as Any) \(json.float as Any) \(json.double as Any)",
            attempt { try json.getBool() },
            attempt { try json.getInt() },
            attempt { try json.getInt8() },
            attempt { try json.getUInt64() },
            attempt { try json.getDouble() },
            attempt { scalars(try json.getString()) },
            attempt { try json.getURL().absoluteString },
            attempt { try Reading.number(json.getNumber()) },
            attempt { try json.getArray().count },
            attempt { try json.getDictionary().count },
        ].joined(separator: " | ")
    }

    static func tree(_ json: JSON, depth: Int = 0) -> String {
        var text = "\(json.currentPath()) \(leaf(json))"
        guard depth < 12 else { return text }
        if let array = json.array {
            for index in array.indices {
                text += "\n" + tree(array[index], depth: depth + 1)
                text += "\n subscript \(json[index].map { $0.currentPath() + leaf($0) } ?? "nil")"
                text += "\n next \(attempt { try json.next(index).currentPath() })"
            }
        }
        if let dictionary = json.dictionary {
            for key in dictionary.keys.sorted(by: { $0.unicodeScalars.lexicographicallyPrecedes($1.unicodeScalars) }) {
                text += "\n key \(scalars(key)) " + tree(dictionary[key]!, depth: depth + 1)
                text += "\n subscript \(json[key].map { $0.currentPath() + leaf($0) } ?? "nil")"
                text += "\n next \(attempt { try json.next(key).currentPath() })"
                text += "\n contains \(json.contains(key)) removed \(json.removed(key).dictionary?.count ?? -1)"
            }
        }
        return text
    }

    static func probes(_ json: JSON) -> String {
        var lines = [String]()
        for key in ["a", "b", "a.b", "url", "id", "missing", ""] {
            lines.append("\(json.contains(key)) \(attempt { leaf(try json.next(key)) })")
            lines.append(json[key].map(leaf) ?? "nil")
        }
        for index in [-1, 0, 1, 99] {
            lines.append("\(index >= 0 && json.contains(index)) \(attempt { leaf(try json.next(index)) })")
            lines.append(json[index].map(leaf) ?? "nil")
        }
        lines.append("\(json.contains("a", "b"))")
        return lines.joined(separator: "\n")
    }

    static func written(_ json: JSON) -> String {
        [
            attempt { String(decoding: try json.data(options: [.sortedKeys, .fragmentsAllowed]), as: UTF8.self) },
            attempt {
                let encoder = JSONEncoder()
                let again = try JSONDecoder().decode(JSON.self, from: encoder.encode(json))
                return "\(again == json) \(tree(again))"
            },
        ].joined(separator: "\n")
    }

    static func changed(_ json: JSON) -> String {
        var copy = json
        copy["new"] = JSON(1)
        copy["a"] = nil
        var appended = json
        appended.append(JSON(["b": JSON("x")]))
        var array = JSON([json, json])
        array.append(json)
        return [tree(copy), tree(appended), tree(array), "\(copy == json) \(appended == json)"].joined(separator: "\n")
    }
}
