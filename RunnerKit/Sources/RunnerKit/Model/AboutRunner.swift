import Foundation

/// Answers that help choose advice. They stay on the iPhone, in the training log.
public struct AboutRunner: Codable, Equatable, Sendable {
    /// One question with four answers. The app asks for nothing it wouldn't use,
    /// so there is no second question about anyone's body.
    public enum Answer: String, Codable, CaseIterable, Identifiable, Sendable {
        case female, male, nonBinary, notSaid
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .female: "Female"
            case .male: "Male"
            case .nonBinary: "Non-binary"
            case .notSaid: "Prefer not to say"
            }
        }
    }

    public var birthYear: Int
    public var answer: Answer

    public init(birthYear: Int, answer: Answer = .notSaid) {
        self.birthYear = birthYear
        self.answer = answer
    }

    /// The age this runner reaches this year. Without a full birthday it can be a year high.
    public func age(on day: Day) -> Int { day.year - birthYear }
}

extension Day {
    public var year: Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        return utc.component(.year, from: Date(timeIntervalSinceReferenceDate: Double(number) * 86_400))
    }
}
