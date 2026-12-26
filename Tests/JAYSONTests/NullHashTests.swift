import Foundation
import JAYSON
import Testing

@Suite
struct NullHashTests {

    @Test
    func `two null values are one element of a set`() throws {
        for _ in 0..<1_000 {
            let read = [try JSON(jsonString: "null"), try JSON(data: Data("null".utf8))]
            let made = [JSON(), JSON.null, nil]
            let values = read + made
            #expect(values.allSatisfy { $0 == values[0] })
            #expect(Set(values.map(\.hashValue)).count == 1)
            #expect(Set(values).count == 1)
        }
    }

    @Test(arguments: [
        "0", "1.5", "12345678901234567890", "true", #""a""#, "[null]", "[1,[null]]",
        #"{"a":null}"#, #"{"a":1,"a":2}"#,
    ])
    func `equal values of one text have equal hashes`(text: String) throws {
        for _ in 0..<100 {
            let first = try JSON(jsonString: text)
            let second = try JSON(jsonString: text)
            #expect(first == second)
            #expect(first.hashValue == second.hashValue)
        }
    }
}
