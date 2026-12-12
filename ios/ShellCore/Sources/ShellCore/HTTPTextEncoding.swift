import Foundation

/// The text encoding `http_request` uses to decode a response body.
public enum HTTPTextEncoding: Equatable, Sendable {
    case utf8
    case gb18030
    case big5

    /// Human-readable name used in decode-failure messages.
    public var displayName: String {
        switch self {
        case .utf8:
            return "UTF-8"
        case .gb18030:
            return "GB18030"
        case .big5:
            return "Big5"
        }
    }

    /// The encoding named by the response's `Content-Type` charset, or UTF-8
    /// when the header is missing or names an unsupported charset.
    public static func resolve(contentType: String?) -> HTTPTextEncoding {
        guard let name = charsetName(in: contentType) else { return .utf8 }
        switch name {
        case "utf-8", "utf8":
            return .utf8
        case "gb18030", "gbk", "gb2312":
            return .gb18030
        case "big5":
            return .big5
        default:
            return .utf8
        }
    }

    /// Lowercased, unquoted value of the `charset` parameter, if present.
    private static func charsetName(in contentType: String?) -> String? {
        guard let contentType else { return nil }
        for parameter in parameters(of: contentType) {
            guard let separator = parameter.firstIndex(of: "=") else { continue }
            let name = String(parameter[..<separator])
                .trimmingCharacters(in: .whitespaces)
            guard name.lowercased() == "charset" else { continue }
            var value = String(parameter[parameter.index(after: separator)...])
                .trimmingCharacters(in: .whitespaces)
            if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
                value = String(value.dropFirst().dropLast())
            }
            return value.lowercased()
        }
        return nil
    }

    /// Splits a header value on the semicolons that are not inside a quoted
    /// parameter value.
    private static func parameters(of value: String) -> [String] {
        var parameters: [String] = []
        var current = ""
        var inQuotes = false
        for character in value {
            switch character {
            case "\"":
                inQuotes.toggle()
                current.append(character)
            case ";" where !inQuotes:
                parameters.append(current)
                current = ""
            default:
                current.append(character)
            }
        }
        parameters.append(current)
        return parameters
    }
}
