import Foundation

private func matches(_ text: String, _ pattern: String) -> Bool {
    text.range(of: pattern, options: .regularExpression) != nil
}

/// The contents of a person's check-in QR code. It only identifies the person; whoever scans it must
/// be a volunteer or organizer, which the backend enforces. The format is shared with Android.
public enum QrPass {
    private static let prefix = "attendance-profiler:v1:"
    private static let uidPattern = "^[A-Za-z0-9_-]{1,128}$"

    /// Returns nil if `uid` could not be a Firebase uid.
    public static func encode(_ uid: String) -> String? { matches(uid, uidPattern) ? prefix + uid : nil }

    /// Returns the uid in `payload`, or nil if it isn't one of our passes.
    public static func decode(_ payload: String?) -> String? {
        guard let trimmed = payload?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.hasPrefix(prefix) else { return nil }
        let uid = String(trimmed.dropFirst(prefix.count))
        return matches(uid, uidPattern) ? uid : nil
    }
}

/// Team codes are project document ids: 10 characters from an alphabet without look-alikes (no 0/O,
/// 1/I/L), shown as "ABCDE-FGHJK". Teammates type the code or scan the team's QR code to join.
public enum TeamCode {
    private static let alphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")
    public static let length = 10
    private static let qrPrefix = "attendance-profiler:team:v1:"
    private static let eventIdPattern = "^[A-Za-z0-9_-]{1,128}$"

    public static func generate() -> String {
        var generator = SystemRandomNumberGenerator()
        return String((0..<length).map { _ in alphabet.randomElement(using: &generator)! })
    }

    /// Accepts what people type: any case, with spaces or dashes. Returns nil if it can't be a code.
    public static func normalize(_ input: String) -> String? {
        let code = input.uppercased().filter { $0.isLetter || $0.isNumber }
        return code.count == length && code.allSatisfy(alphabet.contains) ? code : nil
    }

    public static func display(_ code: String) -> String {
        code.count == length ? "\(code.prefix(5))-\(code.suffix(5))" : code
    }

    public static func qrPayload(eventId: String, code: String) -> String { "\(qrPrefix)\(eventId):\(code)" }

    /// Returns the event id and code from a scanned team QR code, or nil.
    public static func decodeQr(_ payload: String?) -> (eventId: String, code: String)? {
        guard let trimmed = payload?.trimmingCharacters(in: .whitespacesAndNewlines), trimmed.hasPrefix(qrPrefix) else { return nil }
        let body = trimmed.dropFirst(qrPrefix.count)
        guard let colon = body.firstIndex(of: ":") else { return nil }
        let eventId = String(body[..<colon])
        guard let code = normalize(String(body[body.index(after: colon)...])), matches(eventId, eventIdPattern) else { return nil }
        return (eventId, code)
    }
}
