import Foundation
import Testing
@testable import RunnerKit

@Suite struct Chimes {
    private func samples(_ chime: Chime) -> [Double] {
        let body = chime.wav.dropFirst(44)
        return stride(from: body.startIndex, to: body.endIndex, by: 2).map { Double(value(body[$0], body[$0 + 1])) / 32_767 }
    }

    private func value(_ low: UInt8, _ high: UInt8) -> Int16 {
        let bits = UInt16(low) + UInt16(high) * 256
        return Int16(bitPattern: bits)
    }

    /// Counts how often the sound rises out of near silence, which is what an ear counts.
    private func notes(_ chime: Chime) -> Int {
        let window = Chime.rate / 50, all = samples(chime)
        var count = 0, wasLoud = false
        for start in stride(from: 0, to: all.count, by: window) {
            let loudest = all[start..<min(start + window, all.count)].map(abs).max() ?? 0
            let isLoud = loudest > 0.2
            if isLoud, !wasLoud { count += 1 }
            wasLoud = isLoud
        }
        return count
    }

    @Test func oneAgainstThree() throws {
        #expect(notes(.change) == 1 && notes(.easeOff) == 3)
        #expect(Chime(.change(.run)) == Chime.change)
        #expect(Chime(.easeOff) == Chime.easeOff)
        #expect(Chime(.move) == nil)
    }

    @Test func theFileIsWellFormed() {
        for chime in [Chime.change, .easeOff] {
            let data = chime.wav, all = samples(chime)
            func text(_ range: Range<Int>) -> String { String(decoding: data[range], as: UTF8.self) }
            #expect(text(0..<4) == "RIFF")
            #expect(text(8..<16) == "WAVEfmt ")
            #expect(text(36..<40) == "data")
            var size = 0
            for byte in data[40..<44].reversed() { size = size * 256 + Int(byte) }
            #expect(size == data.count - 44)
            #expect(abs(Double(all.count) / Double(Chime.rate) - chime.seconds) < 0.01)
            let loudest = all.map(abs).max()!, ends = max(abs(all.first!), abs(all.last!))
            #expect(loudest < 0.95 && ends < 0.01, "no clipping and no clicks")
        }
    }
}
