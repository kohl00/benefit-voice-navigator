import Foundation

public enum SpeechFormatter {
    public static func readDigits(_ value: String) -> String {
        value.map { character in
            if character.isNumber {
                return String(character)
            }
            if character == "-" {
                return "dash"
            }
            return String(character)
        }
        .joined(separator: " ")
    }

    public static func compactIdentifier(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "")
            .uppercased()
    }
}
