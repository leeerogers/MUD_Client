import Foundation

/// 武神传说2 服务端结构化数据包动态值表示（兼容 JSON 与非标准 JSON5 对象字面量）
public enum MudJSONValue: Sendable, Equatable {
    case object([String: MudJSONValue])
    case array([MudJSONValue])
    case string(String)
    case int(Int)
    case double(Double)
    case bool(Bool)
    case null

    // MARK: - 安全链式读取器

    public subscript(key: String) -> MudJSONValue {
        if case let .object(dict) = self {
            return dict[key] ?? .null
        }
        return .null
    }

    public subscript(index: Int) -> MudJSONValue {
        if case let .array(arr) = self, index >= 0, index < arr.count {
            return arr[index]
        }
        return .null
    }

    public var isNull: Bool {
        if case .null = self { return true }
        return false
    }

    public var object: [String: MudJSONValue]? {
        if case let .object(dict) = self { return dict }
        return nil
    }

    public var array: [MudJSONValue]? {
        if case let .array(arr) = self { return arr }
        return nil
    }

    public var string: String? {
        switch self {
        case let .string(s): return s
        case let .int(i): return String(i)
        case let .double(d): return String(d)
        case let .bool(b): return b ? "true" : "false"
        default: return nil
        }
    }

    public var stringValue: String {
        string ?? ""
    }

    public var int: Int? {
        switch self {
        case let .int(i): return i
        case let .double(d) where d.isFinite: return Int(d)
        case let .bool(b): return b ? 1 : 0
        case let .string(s):
            let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
            if let v = Int(trimmed) { return v }
            if let d = Double(trimmed), d.isFinite { return Int(d) }
            return nil
        default:
            return nil
        }
    }

    public var intValue: Int {
        int ?? 0
    }

    public var double: Double? {
        switch self {
        case let .double(d): return d
        case let .int(i): return Double(i)
        case let .string(s): return Double(s.trimmingCharacters(in: .whitespacesAndNewlines))
        default: return nil
        }
    }

    public var doubleValue: Double {
        double ?? 0.0
    }

    public var bool: Bool? {
        switch self {
        case let .bool(b): return b
        case let .int(i): return i != 0
        case let .double(d): return d != 0
        case let .string(s):
            let lower = s.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if lower == "true" || lower == "1" { return true }
            if lower == "false" || lower == "0" || lower.isEmpty { return false }
            return nil
        default:
            return nil
        }
    }

    public var boolValue: Bool {
        bool ?? false
    }
}

/// 纯 Swift 高性能递归下降 JSON5 解析器
/// 专为 MUD 服务端下发的紧凑 JS 对象字面量设计（如 `{type:'roles',roles:[{name:'无名侠客',id:'role_demo_001'}]}`）
public enum JSON5Parser {
    public struct ParseError: Error, LocalizedError {
        public let message: String
        public let offset: Int
        public var errorDescription: String? { "JSON5 解析错误 (@\(offset)): \(message)" }
    }

    public static func parse(_ text: String) throws -> MudJSONValue {
        // 先尝试标准 JSON 快速通道
        if let data = text.data(using: .utf8),
           let obj = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]) {
            return convertFoundationObject(obj)
        }
        var cursor = Cursor(text)
        cursor.skipWhitespaceAndComments()
        let value = try cursor.parseValue()
        cursor.skipWhitespaceAndComments()
        return value
    }

    private static func convertFoundationObject(_ any: Any) -> MudJSONValue {
        if any is NSNull {
            return .null
        }
        if let num = any as? NSNumber {
            if CFGetTypeID(num) == CFBooleanGetTypeID() {
                return .bool(num.boolValue)
            }
            let objCType = String(cString: num.objCType)
            if ["f", "d"].contains(objCType) {
                let d = num.doubleValue
                if d.rounded() == d, d >= Double(Int.min), d <= Double(Int.max) {
                    return .int(Int(d))
                }
                return .double(d)
            }
            return .int(num.intValue)
        }
        if let str = any as? String {
            return .string(str)
        }
        if let arr = any as? [Any] {
            return .array(arr.map(convertFoundationObject))
        }
        if let dict = any as? [String: Any] {
            var out: [String: MudJSONValue] = [:]
            out.reserveCapacity(dict.count)
            for (k, v) in dict {
                out[k] = convertFoundationObject(v)
            }
            return .object(out)
        }
        return .null
    }

    private struct Cursor {
        let scalars: [UnicodeScalar]
        var index: Int = 0

        init(_ string: String) {
            self.scalars = Array(string.unicodeScalars)
        }

        var isAtEnd: Bool { index >= scalars.count }

        func peek(_ ahead: Int = 0) -> UnicodeScalar? {
            let pos = index + ahead
            guard pos >= 0, pos < scalars.count else { return nil }
            return scalars[pos]
        }

        mutating func advance(_ count: Int = 1) {
            index = min(scalars.count, index + count)
        }

        mutating func skipWhitespaceAndComments() {
            while let ch = peek() {
                if ch == " " || ch == "\t" || ch == "\n" || ch == "\r" || ch == "\u{00A0}" || ch == "\u{FEFF}" {
                    advance()
                    continue
                }
                if ch == "/", let next = peek(1) {
                    if next == "/" {
                        advance(2)
                        while let c = peek(), c != "\n", c != "\r" {
                            advance()
                        }
                        continue
                    } else if next == "*" {
                        advance(2)
                        while let c = peek() {
                            if c == "*", peek(1) == "/" {
                                advance(2)
                                break
                            }
                            advance()
                        }
                        continue
                    }
                }
                break
            }
        }

        mutating func parseValue() throws -> MudJSONValue {
            skipWhitespaceAndComments()
            guard let ch = peek() else {
                throw ParseError(message: "意外到达输入末尾", offset: index)
            }

            switch ch {
            case "{":
                return try parseObject()
            case "[":
                return try parseArray()
            case "\"", "'":
                return .string(try parseString(quote: ch))
            case "+", "-", ".", "0"..."9":
                return try parseNumberOrSpecialSign()
            default:
                let ident = parseIdentifier()
                switch ident {
                case "true": return .bool(true)
                case "false": return .bool(false)
                case "null", "undefined", "NaN": return .null
                case "Infinity": return .double(.infinity)
                default:
                    if !ident.isEmpty {
                        return .string(ident)
                    }
                    throw ParseError(message: "无法识别的字符 '\(ch)'", offset: index)
                }
            }
        }

        mutating func parseObject() throws -> MudJSONValue {
            advance() // consume '{'
            var dict: [String: MudJSONValue] = [:]
            while true {
                skipWhitespaceAndComments()
                guard let ch = peek() else {
                    break
                }
                if ch == "}" {
                    advance()
                    break
                }
                if ch == "," {
                    advance()
                    continue
                }
                let key: String
                if ch == "\"" || ch == "'" {
                    key = try parseString(quote: ch)
                } else {
                    key = parseObjectKeyToken()
                }
                skipWhitespaceAndComments()
                guard peek() == ":" else {
                    throw ParseError(message: "对象键 '\(key)' 后缺少冒号 ':'", offset: index)
                }
                advance() // consume ':'
                let val = try parseValue()
                dict[key] = val
                skipWhitespaceAndComments()
                if peek() == "," {
                    advance()
                } else if peek() == "}" {
                    advance()
                    break
                }
            }
            return .object(dict)
        }

        mutating func parseArray() throws -> MudJSONValue {
            advance() // consume '['
            var items: [MudJSONValue] = []
            while true {
                skipWhitespaceAndComments()
                guard let ch = peek() else {
                    break
                }
                if ch == "]" {
                    advance()
                    break
                }
                if ch == "," {
                    // JS 稀疏数组空槽位 `[1,,2]` 容错为 `.null`
                    advance()
                    items.append(.null)
                    continue
                }
                let val = try parseValue()
                items.append(val)
                skipWhitespaceAndComments()
                if peek() == "," {
                    advance()
                } else if peek() == "]" {
                    advance()
                    break
                }
            }
            return .array(items)
        }

        mutating func parseString(quote: UnicodeScalar) throws -> String {
            advance() // consume opening quote
            var out = String.UnicodeScalarView()
            while let ch = peek() {
                advance()
                if ch == quote {
                    return String(out)
                }
                if ch == "\\" {
                    guard let esc = peek() else { break }
                    advance()
                    switch esc {
                    case "\"": out.append("\"")
                    case "'": out.append("'")
                    case "\\": out.append("\\")
                    case "/": out.append("/")
                    case "n": out.append("\n")
                    case "r": out.append("\r")
                    case "t": out.append("\t")
                    case "b": out.append("\u{0008}")
                    case "f": out.append("\u{000C}")
                    case "0": out.append("\u{0000}")
                    case "\n":
                        break // 行续接
                    case "\r":
                        if peek() == "\n" { advance() }
                    case "x":
                        if let hexVal = readHex(count: 2), let scalar = UnicodeScalar(hexVal) {
                            out.append(scalar)
                        }
                    case "u":
                        if let high = readHex(count: 4) {
                            if (0xD800...0xDBFF).contains(high),
                               peek() == "\\", peek(1) == "u" {
                                advance(2)
                                if let low = readHex(count: 4), (0xDC00...0xDFFF).contains(low) {
                                    let combined = 0x10000 + ((high - 0xD800) << 10) + (low - 0xDC00)
                                    if let scalar = UnicodeScalar(combined) {
                                        out.append(scalar)
                                        continue
                                    }
                                }
                            }
                            if let scalar = UnicodeScalar(high) {
                                out.append(scalar)
                            }
                        }
                    default:
                        out.append(esc)
                    }
                } else {
                    out.append(ch)
                }
            }
            return String(out)
        }

        mutating func readHex(count: Int) -> UInt32? {
            guard index + count <= scalars.count else { return nil }
            var acc: UInt32 = 0
            for offset in 0..<count {
                let s = scalars[index + offset]
                let digit: UInt32
                switch s.value {
                case 48...57: digit = s.value - 48
                case 65...70: digit = s.value - 55
                case 97...102: digit = s.value - 87
                default: return nil
                }
                acc = (acc << 4) | digit
            }
            advance(count)
            return acc
        }

        mutating func parseNumberOrSpecialSign() throws -> MudJSONValue {
            let start = index
            var sign = 1
            if let ch = peek(), ch == "+" || ch == "-" {
                if ch == "-" { sign = -1 }
                advance()
            }
            if let ch = peek(), (ch == "I" || ch == "N") {
                let ident = parseIdentifier()
                if ident == "Infinity" {
                    return .double(sign < 0 ? -.infinity : .infinity)
                }
                return .null
            }
            if peek() == "0", let x = peek(1), x == "x" || x == "X" {
                advance(2)
                var hexStr = ""
                while let c = peek(), isHexDigit(c) {
                    hexStr.unicodeScalars.append(c)
                    advance()
                }
                let val = Int(hexStr, radix: 16) ?? 0
                return .int(sign * val)
            }

            index = start
            var numView = String.UnicodeScalarView()
            var hasDotOrExp = false
            if let s = peek(), s == "+" || s == "-" {
                if s == "-" { numView.append(s) }
                advance()
            }
            while let c = peek() {
                if ("0"..."9").contains(c) {
                    numView.append(c)
                    advance()
                } else if c == "." {
                    hasDotOrExp = true
                    numView.append(c)
                    advance()
                } else if c == "e" || c == "E" {
                    hasDotOrExp = true
                    numView.append(c)
                    advance()
                    if let es = peek(), es == "+" || es == "-" {
                        numView.append(es)
                        advance()
                    }
                } else {
                    break
                }
            }

            let raw = String(numView)
            if !hasDotOrExp, let i = Int(raw) {
                return .int(i)
            }
            let normalized: String
            if raw.hasPrefix(".") {
                normalized = "0" + raw
            } else if raw.hasPrefix("-.") {
                normalized = "-0." + raw.dropFirst(2)
            } else {
                normalized = raw
            }
            if let d = Double(normalized) {
                if !hasDotOrExp, d >= Double(Int.min), d <= Double(Int.max) {
                    return .int(Int(d))
                }
                return .double(d)
            }
            throw ParseError(message: "非法数值 '\(raw)'", offset: start)
        }

        mutating func parseIdentifier() -> String {
            var out = String.UnicodeScalarView()
            while let c = peek() {
                if isIdentifierChar(c) {
                    out.append(c)
                    advance()
                } else {
                    break
                }
            }
            return String(out)
        }

        mutating func parseObjectKeyToken() -> String {
            var out = String.UnicodeScalarView()
            while let c = peek() {
                if c == ":" || c == " " || c == "\t" || c == "\n" || c == "\r" || c == "," || c == "}" {
                    break
                }
                out.append(c)
                advance()
            }
            return String(out)
        }

        private func isHexDigit(_ s: UnicodeScalar) -> Bool {
            (48...57).contains(s.value) || (65...70).contains(s.value) || (97...102).contains(s.value)
        }

        private func isIdentifierChar(_ s: UnicodeScalar) -> Bool {
            let v = s.value
            return (48...57).contains(v)
                || (65...90).contains(v)
                || (97...122).contains(v)
                || s == "_"
                || s == "$"
                || v >= 0x80
        }
    }
}
