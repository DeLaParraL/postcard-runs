import Foundation

/// The alerts as sound, for a runner with headphones on. Like the taps, they differ in rhythm first.
/// They are drawn from math instead of stored as files, so they are small and entirely our own.
public struct Chime: Equatable, Sendable {
    /// When each note starts, in seconds, and how high it is.
    public let notes: [(start: Double, pitch: Double)]
    public static func == (a: Chime, b: Chime) -> Bool { a.notes.elementsEqual(b.notes) { $0 == $1 } }

    /// Seconds between the three parts of "ease off", shared with the taps so both keep time together.
    public static let beat = 0.7
    static let noteLength = 0.55
    static let rate = 22_050

    /// One bright note: time to run or walk.
    public static let change = Chime(notes: [(0, 1318.5)])
    /// Three lower notes: slow down.
    public static let easeOff = Chime(notes: (0..<3).map { (Double($0) * beat, 659.3) })

    public init?(_ cue: RunCoach.Cue) {
        switch cue {
        case .change: self = .change
        case .easeOff: self = .easeOff
        case .move: return nil
        }
    }
    private init(notes: [(start: Double, pitch: Double)]) { self.notes = notes }

    public var seconds: Double { (notes.last?.start ?? 0) + Self.noteLength }

    /// The sound as a WAV file in memory: one channel, 16 bits.
    public var wav: Data {
        let count = Int(seconds * Double(Self.rate))
        var samples = [Double](repeating: 0, count: count)
        for note in notes {
            let first = Int(note.start * Double(Self.rate))
            for offset in 0..<Int(Self.noteLength * Double(Self.rate)) where first + offset < count {
                let time = Double(offset) / Double(Self.rate)
                // A quick start and a bell-like fade. The soft ends keep it from clicking.
                let shape = min(1, time / 0.008) * exp(-6 * time) * min(1, (Self.noteLength - time) / 0.03)
                let wave = sin(2 * .pi * note.pitch * time) + 0.35 * sin(4 * .pi * note.pitch * time)
                samples[first + offset] += 0.6 * shape * wave
            }
        }
        let bytes = UInt32(count * 2)
        var data = Data("RIFF".utf8)
        func add<T: FixedWidthInteger>(_ value: T) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        add(36 + bytes)
        data.append(Data("WAVEfmt ".utf8))
        add(UInt32(16)); add(UInt16(1)); add(UInt16(1))
        add(UInt32(Self.rate)); add(UInt32(Self.rate * 2)); add(UInt16(2)); add(UInt16(16))
        data.append(Data("data".utf8))
        add(bytes)
        for sample in samples { add(Int16(max(-1, min(1, sample)) * 32_767)) }
        return data
    }
}
