import Foundation

/// Answers that help choose a safe plan. They stay on the iPhone, in the training log.
public struct AboutRunner: Codable, Equatable, Sendable {
    public enum Gender: String, Codable, CaseIterable, Identifiable, Sendable {
        case woman, man, nonBinary, notSaid
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .woman: "Woman"
            case .man: "Man"
            case .nonBinary: "Non-binary"
            case .notSaid: "Prefer not to say"
            }
        }
    }

    /// What the running research calls sex. The plan uses this and never the gender above.
    public enum Sex: String, Codable, CaseIterable, Identifiable, Sendable {
        case female, male, notSaid
        public var id: String { rawValue }
        public var name: String {
            switch self {
            case .female: "Female"
            case .male: "Male"
            case .notSaid: "Not sure or prefer not to say"
            }
        }
    }

    public var birthYear: Int
    public var gender: Gender
    public var sex: Sex

    public init(birthYear: Int, gender: Gender = .notSaid, sex: Sex = .notSaid) {
        self.birthYear = birthYear
        self.gender = gender
        self.sex = sex
    }

    /// Without a full birthday the age can be a year off, so each rule uses the careful end.
    public func ages(in year: Int) -> ClosedRange<Int> {
        let oldest = max(year - birthYear, 1)
        return (oldest - 1)...oldest
    }
}

extension Day {
    public var year: Int {
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        return utc.component(.year, from: Date(timeIntervalSinceReferenceDate: Double(number) * 86_400))
    }
}
