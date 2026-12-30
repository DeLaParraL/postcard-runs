import Foundation

/// The one-tap morning question. Only the runner can report pain, soreness or illness.
public enum CheckIn: String, Codable, CaseIterable, Sendable {
    case great, okay, tiredOrSore
    case headCold, illness, pain, emergency

    public static let everyday: [CheckIn] = [.great, .okay, .tiredOrSore]
    public static let problems: [CheckIn] = [.headCold, .illness, .pain, .emergency]

    public var name: String {
        switch self {
        case .great: "Great"
        case .okay: "Okay"
        case .tiredOrSore: "Tired or very sore"
        case .headCold: "I have a head cold"
        case .illness: "Fever, chesty cough or stomach illness"
        case .pain: "Pain that changes how I move"
        case .emergency: "Chest pain, fainting, unusual breathlessness or an irregular heartbeat"
        }
    }
}

public enum RunFeeling: String, Codable, CaseIterable, Sendable {
    case easy, good, veryHard

    public var name: String {
        switch self {
        case .easy: "Easy"
        case .good: "Good"
        case .veryHard: "Very hard"
        }
    }
}
