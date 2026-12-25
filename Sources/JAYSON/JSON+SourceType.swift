// JSON+SourceType.swift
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

extension JSON {

    public enum SourceType: CustomStringConvertible {

        case number(NSNumber)
        case string(String)
        case bool(Bool)
        case array([Any])
        case dictionary([String: Any])
        case null

        public var description: String {
            switch self {
            case .number:
                return "number"

            case .string:
                return "string"

            case .bool:
                return "bool"

            case .array:
                return "array"

            case .dictionary:
                return "dictionary"

            case .null:
                return "null"
            }
        }
    }

    public var sourceType: SourceType {
        switch unsafe source {
        case let number as NSNumber:
            if number.isBool {
                return .bool(number.boolValue)
            }
            return .number(number)

        case let s as String:
            return .string(s)

        case _ as NSNull:
            return .null

        case let s as [Any]:
            return .array(s)

        case let s as [String: Any]:
            return .dictionary(s)

        default:
            fatalError("What happen? Unsupported Type.")
        }
    }

}

extension NSNumber {

    fileprivate var isBool: Bool {
        let objCType = unsafe String(cString: self.objCType)
        guard
            (compare(trueNumber) == ComparisonResult.orderedSame && objCType == trueObjCType)
                || (compare(falseNumber) == ComparisonResult.orderedSame && objCType == falseObjCType)
        else {
            return false
        }
        return true
    }
}

private let trueNumber = NSNumber(value: true)
private let falseNumber = NSNumber(value: false)
private let trueObjCType = unsafe String(cString: trueNumber.objCType)
private let falseObjCType = unsafe String(cString: falseNumber.objCType)
