import Foundation

public enum Activity: Equatable, Sendable {
    case getHelp, seeDoctor, rest, done
    case walk(minutes: ClosedRange<Int>)
    case strength(minutes: ClosedRange<Int>)
    case run(PlannedRun)

    public enum Kind: String, Codable, Sendable { case getHelp, seeDoctor, rest, done, walk, strength, run }

    public var kind: Kind {
        switch self {
        case .getHelp: .getHelp
        case .seeDoctor: .seeDoctor
        case .rest: .rest
        case .done: .done
        case .walk: .walk
        case .strength: .strength
        case .run: .run
        }
    }
}
