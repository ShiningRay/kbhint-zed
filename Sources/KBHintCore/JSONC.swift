import Foundation

/// Minimal JSON-with-comments and trailing-comma reader for Zed configs.
public enum JSONC {
    public static func strip(_ input: String) -> String {
        var out = String()
        out.reserveCapacity(input.count)
        var index = input.startIndex
        var inString = false
        var escaped = false

        while index < input.endIndex {
            let char = input[index]

            if inString {
                out.append(char)
                if escaped {
                    escaped = false
                } else if char == "\\" {
                    escaped = true
                } else if char == "\"" {
                    inString = false
                }
                index = input.index(after: index)
                continue
            }

            if char == "\"" {
                inString = true
                out.append(char)
                index = input.index(after: index)
                continue
            }

            if char == "/", index < input.endIndex {
                let next = input.index(after: index)
                if next < input.endIndex, input[next] == "/" {
                    var cursor = next
                    while cursor < input.endIndex, input[cursor] != "\n" {
                        cursor = input.index(after: cursor)
                    }
                    index = cursor
                    continue
                }
                if next < input.endIndex, input[next] == "*" {
                    var cursor = input.index(after: next)
                    while cursor < input.endIndex {
                        if input[cursor] == "*", input.index(after: cursor) < input.endIndex,
                           input[input.index(after: cursor)] == "/" {
                            cursor = input.index(after: input.index(after: cursor))
                            break
                        }
                        cursor = input.index(after: cursor)
                    }
                    index = cursor
                    continue
                }
            }

            out.append(char)
            index = input.index(after: index)
        }

        return removeTrailingCommas(out)
    }

    public static func parse(_ input: String) throws -> Any {
        let data = Data(strip(input).utf8)
        return try JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
    }

    private static func removeTrailingCommas(_ input: String) -> String {
        var chars = Array(input)
        var inString = false
        var escaped = false
        var index = 0
        while index < chars.count {
            let char = chars[index]
            if inString {
                if escaped {
                    escaped = false
                } else if char == "\\" {
                    escaped = true
                } else if char == "\"" {
                    inString = false
                }
                index += 1
                continue
            }
            if char == "\"" {
                inString = true
                index += 1
                continue
            }
            if char == "," {
                var look = index + 1
                while look < chars.count, chars[look].isWhitespace {
                    look += 1
                }
                if look < chars.count, chars[look] == "}" || chars[look] == "]" {
                    chars.remove(at: index)
                    continue
                }
            }
            index += 1
        }
        return String(chars)
    }
}
