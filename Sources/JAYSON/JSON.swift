// JSON.swift
//
// Copyright (c) 2016 muukii
//
// Permission is hereby granted, free of charge, to any person obtaining a copy
// of this software and associated documentation files (the "Software"), to deal
// in the Software without restriction, including without limitation the rights
// to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
// copies of the Software, and to permit persons to whom the Software is
// furnished to do so, subject to the following conditions:
//
// The above copyright notice and this permission notice shall be included in
// all copies or substantial portions of the Software.
//
// THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
// IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
// FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
// AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
// LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
// OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN
// THE SOFTWARE.

public import Foundation
import IETF_RFC_8259
import IETF_RFC_8259_Foundation_Integration

public protocol JSONEnvironmentKey {
    associatedtype Value: Sendable
}

private struct JSONEnvironmentKeyPath: Hashable, @unchecked Sendable {
    let rawValue: AnyKeyPath

    init<Key>(_ key: Key.Type) {
        self.rawValue = \Key.self
    }
}

public struct JSONEnvironment: Sendable {
    private var values: [JSONEnvironmentKeyPath: any Sendable] = [:]

    public init() {}
}

public enum JSONError: Error {
    case notFoundKey(key: String, json: JSON)
    case notFoundIndex(index: Int, json: JSON)
    case failedToGetString(json: JSON)
    case failedToGetBool(json: JSON)
    case failedToGetNumber(json: JSON)
    case failedToGetArray(json: JSON)
    case failedToGetDictionary(json: JSON)
    case failedToParseURL(json: JSON)
    case decodeError(json: JSON, decodeError: any Error)
    case failedToInitializeFromJSONString(String)
    case invalidJSONObject
}

public struct JSON: Hashable, Sendable {

    nonisolated(unsafe)
        public internal(set) var source: Any

    let breadcrumb: Breadcrumb?
    public var environment: JSONEnvironment

    public init(_ object: any JSONWritableType) {
        self.init(source: object.jsonValueBox.source, breadcrumb: nil)
    }

    public init(_ object: [any JSONWritableType]) {
        self.init(source: object.map { $0.jsonValueBox.source }, breadcrumb: nil)
    }

    public init(_ object: [JSON]) {
        self.init(object, environment: JSONEnvironment())
    }

    public init(_ object: [JSON], environment: JSONEnvironment) {
        self.init(
            source: object.map { unsafe $0.source },
            breadcrumb: nil,
            environment: environment
        )
    }

    public init(_ object: [String: JSON]) {
        self.init(object, environment: JSONEnvironment())
    }

    public init(_ object: [String: JSON], environment: JSONEnvironment) {
        self.init(
            source: object.reduce(into: [String: Any]()) { dictionary, object in
                dictionary[object.key] = unsafe object.value.source
            },
            breadcrumb: nil,
            environment: environment
        )
    }

    public init(_ object: [String: any JSONWritableType]) {
        self.init(
            source: object.reduce(into: [String: Any]()) { dictionary, object in
                dictionary[object.key] = object.value.jsonValueBox.source
            },
            breadcrumb: nil
        )
    }

    public init() {
        self.init(source: NSNull(), breadcrumb: nil)
    }

    public init(jsonString: consuming sending String) throws(JSONError) {
        guard let data = jsonString.data(using: .utf8) else {
            throw JSONError.failedToInitializeFromJSONString(jsonString)
        }
        try self.init(data: data)
    }

    public init(data: sending Data) throws(JSONError) {
        let source = try Self.parse(data: data)
        self.init(source: source, breadcrumb: nil)
    }

    public init(data: sending Data, environment: JSONEnvironment) throws(JSONError) {
        let source = try Self.parse(data: data, environment: environment)
        self.init(
            source: source,
            breadcrumb: nil,
            environment: environment
        )
    }

    public init(any: sending Any) throws(JSONError) {
        guard JSONSerialization.isValidJSONObject(any) else {
            throw JSONError.invalidJSONObject
        }
        self.init(source: any, breadcrumb: nil)
    }

    private init(
        source: Any,
        breadcrumb: Breadcrumb?,
        environment: JSONEnvironment = .init()
    ) {
        unsafe self.source = source
        self.breadcrumb = breadcrumb
        self.environment = environment
    }
}

extension JSONError {
    public var environment: JSONEnvironment? {
        switch self {
        case .notFoundKey(_, let json),
            .notFoundIndex(_, let json),
            .failedToGetString(let json),
            .failedToGetBool(let json),
            .failedToGetNumber(let json),
            .failedToGetArray(let json),
            .failedToGetDictionary(let json),
            .failedToParseURL(let json),
            .decodeError(let json, _):
            return json.environment

        case .failedToInitializeFromJSONString, .invalidJSONObject:
            return nil
        }
    }
}

extension JSON {

    struct Breadcrumb: Sendable {

        enum Component {
            case key(String)
            case index(Int)
        }

        var component: [Component]

        init(key: String) {
            component = [.key(key)]
        }

        init(index: Int) {
            component = [.index(index)]
        }

        consuming func appending(_ component: Component) -> Self {
            self.component.append(component)
            return self
        }

        func renderPath() -> String {
            return component.map { c in
                switch c {
                case .key(let key):
                    return "[\"\(key)\"]"

                case .index(let index):
                    return "[\(index)]"
                }
            }.joined()
        }

    }
}

extension JSON {

    fileprivate mutating func set(any: Any?, for key: String) {
        if unsafe source is NSNull {
            unsafe source = [String: Any]()
        }

        guard var dictionary = unsafe source as? [String: Any] else {
            return
        }

        dictionary[key] = any
        unsafe source = dictionary
    }

    public subscript(key: String) -> JSON? {
        get {
            return unsafe (source as? NSDictionary)
                .flatMap {
                    let value = $0[key]
                    if value is NSNull {
                        return nil
                    }
                    return value
                }
                .map {
                    derived(
                        source: $0,
                        breadcrumb: breadcrumb?.appending(.key(key)) ?? Breadcrumb(key: key)
                    )
                }
        }
        set {
            unsafe set(any: newValue?.source, for: key)
        }
    }

    public subscript(index: Int) -> JSON? {
        get {
            let childBreadcrumb = breadcrumb?.appending(.index(index)) ?? Breadcrumb(index: index)
            return unsafe (source as? NSArray)
                .flatMap {
                    if index >= 0, index < $0.count {
                        return $0[index]
                    }
                    return nil
                }
                .map {
                    derived(
                        source: $0,
                        breadcrumb: childBreadcrumb
                    )
                } ?? derived(source: NSNull(), breadcrumb: childBreadcrumb)
        }
    }
}

extension JSON {

    public mutating func append(_ json: JSON) {
        guard let appendDictionary = unsafe json.source as? NSDictionary else {
            return
        }

        for value in appendDictionary {
            guard let key = value.key as? String else { continue }
            set(any: value.value, for: key)
        }
    }
}

extension JSON {

    private func _next(_ key: String) throws(JSONError) -> JSON {
        var result = self
        for keyPart in key.split(separator: ".").map(String.init) {
            guard let value = result[keyPart] else {
                throw JSONError.notFoundKey(key: keyPart, json: self)
            }
            result = value
        }
        return result
    }

    private func _next(_ keys: [String]) throws(JSONError) -> JSON {
        var result = self
        for key in keys {
            result = try result._next(key)
        }
        return result
    }

    public func next(_ key: String...) throws(JSONError) -> JSON {
        return try _next(key)
    }

    public func next<T: RawRepresentable>(_ key: T) throws(JSONError) -> JSON where T.RawValue == String {
        return try _next(key.spelled)
    }

    public func next(_ index: Int) throws(JSONError) -> JSON {
        guard let value = self[index], unsafe !(value.source is NSNull) else {
            throw JSONError.notFoundIndex(index: index, json: self)
        }
        return value
    }

    public func next<T: RawRepresentable>(_ key: T) throws(JSONError) -> JSON where T.RawValue == Int {
        return try next(key.position)
    }

    public func removed(_ key: String) -> JSON {

        guard let _source = unsafe (source as? NSDictionary)?.mutableCopy() as? NSMutableDictionary else {
            return self
        }
        _source.removeObject(forKey: key)
        return derived(source: _source, breadcrumb: breadcrumb)
    }

    public func contains(_ key: String...) -> Bool {
        contains(key)
    }

    public func contains(_ keys: [String]) -> Bool {
        var _source: Any = unsafe self.source
        for key in keys {
            guard
                let dictionary = _source as? NSDictionary,
                let nextSource = dictionary.value(forKey: key)
            else {
                return false
            }
            _source = nextSource
        }
        return true
    }

    public func contains(_ key: String) -> Bool {

        guard let dictionary = unsafe (source as? NSDictionary) else {
            return false
        }

        return dictionary.value(forKey: key) != nil

    }

    public func contains(_ index: Int) -> Bool {

        guard let array = unsafe (source as? NSArray) else {
            return false
        }

        return index < array.count
    }
}

extension JSON: Swift.ExpressibleByNilLiteral {
    public init(nilLiteral: ()) {
        self.init()
    }
}

extension JSON: Swift.ExpressibleByStringLiteral {

    public init(stringLiteral value: StringLiteralType) {
        self.init(value)
    }

    public init(extendedGraphemeClusterLiteral value: StringLiteralType) {
        self.init(value)
    }

    public init(unicodeScalarLiteral value: StringLiteralType) {
        self.init(value)
    }
}

extension JSON: Swift.ExpressibleByIntegerLiteral {

    public init(integerLiteral value: IntegerLiteralType) {
        self.init(value)
    }
}

extension JSON: Swift.ExpressibleByBooleanLiteral {

    public init(booleanLiteral value: BooleanLiteralType) {
        self.init(value)
    }
}

extension JSON: Swift.ExpressibleByFloatLiteral {

    public init(floatLiteral value: FloatLiteralType) {
        self.init(value)
    }
}

extension JSON: Swift.ExpressibleByDictionaryLiteral {

    public init(dictionaryLiteral elements: (String, JSON)...) {
        let dictionary = elements.reduce([String: JSON]()) { dic, element in
            var dic = dic
            dic[element.0] = element.1
            return dic
        }
        self.init(dictionary)
    }
}

extension JSON: Swift.ExpressibleByArrayLiteral {
    public init(arrayLiteral elements: JSON...) {
        self.init(elements)
    }
}

extension JSONEnvironment {

    public subscript<Key: JSONEnvironmentKey>(key: Key.Type) -> Key.Value? {
        get {
            values[JSONEnvironmentKeyPath(key)] as? Key.Value
        }
        set {
            let keyPath = JSONEnvironmentKeyPath(key)
            if let newValue {
                values[keyPath] = newValue
            } else {
                values.removeValue(forKey: keyPath)
            }
        }
    }
}

extension JSON {

    public static func == (lhs: JSON, rhs: JSON) -> Bool {
        return unsafe (lhs.source as? NSObject) == (rhs.source as? NSObject)
    }

    public func hash(into hasher: inout Hasher) {
        if unsafe source is NSNull {
            hasher.combine(0)
        } else {
            unsafe hasher.combine(self.source as? NSObject)
        }
    }

    public static let null = JSON()

    private static func parse(
        data: Data,
        environment: JSONEnvironment = .init()
    ) throws(JSONError) -> Any {
        let source: Any
        do {
            #if canImport(Darwin)
                source =
                    try IETF.RFC.`8259`.Value(text: data)?.foundation
                    ?? JSONSerialization.jsonObject(with: data, options: .allowFragments)
            #else
                source = try IETF.RFC.`8259`.Value.foundation(text: data, options: .allowFragments)
            #endif
        } catch {
            let json = JSON(source: NSNull(), breadcrumb: nil, environment: environment)
            throw JSONError.decodeError(json: json, decodeError: error)
        }
        return source
    }

    public func data(options: JSONSerialization.WritingOptions = []) throws(JSONError) -> Data {
        guard unsafe JSONSerialization.isValidJSONObject(source) else {
            throw JSONError.invalidJSONObject
        }
        do {
            #if canImport(Darwin)
                return try unsafe JSONSerialization.data(withJSONObject: source, options: options)
            #else
                return try unsafe IETF.RFC.`8259`.Value.data(foundation: source, options: options)
            #endif
        } catch {
            throw JSONError.decodeError(json: self, decodeError: error)
        }
    }

    public func currentPath() -> String {
        return breadcrumb?.renderPath() ?? ""
    }

    func derived(source: Any, breadcrumb: Breadcrumb?) -> JSON {
        JSON(
            source: source,
            breadcrumb: breadcrumb,
            environment: environment
        )
    }
}

extension RawRepresentable where RawValue == String {
    fileprivate var spelled: String { rawValue }
}

extension RawRepresentable where RawValue == Int {
    fileprivate var position: Int { rawValue }
}
