import Foundation

/// How long to walk at the end of a run.
///
/// Hospitals and universities suggest 5 to 10 minutes, and 10 to 15 after intense exercise. None of them gives a formula
/// for each length of run, so the steps in between are a guess. They stay far below 30 minutes, because a review of the
/// research says longer cool-downs may slow the body in restocking its energy.
public enum CoolDown {
    /// `main` is everything between the two walks, walking breaks included.
    public static func minutes(after main: Double, style: PlannedRun.Style) -> Double {
        let byLength: Double = switch main {
        case ...30: 5
        case ...60: 7      // guess
        case ...120: 10
        default: 15
        }
        // Faster running raises the heart rate most, so it gets more time to come down.
        return style == .faster ? max(byLength, 10) : byLength
    }

    /// Splits a fixed total into the main part and the cool-down, for plans that count the walks in the distance.
    static func split(total: Double, warmup: Double = 5, style: PlannedRun.Style) -> (main: Double, cooldown: Double) {
        for cooldown in [5.0, 7, 10, 15] {
            let main = total - warmup - cooldown
            if minutes(after: main, style: style) <= cooldown { return (max(main, 5), cooldown) }
        }
        return (max(total - warmup - 15, 5), 15)
    }

    /// Said beside the plan. It promises only what the research supports.
    public static func why(_ run: PlannedRun) -> String? {
        if run.isRealRace { return "After the finish line, keep walking for 10 to 15 minutes. Stopping suddenly can make you dizzy." }
        guard run.cooldown >= 5 else { return nil }
        let reason = run.style == .faster ? " It's longer today because the run is harder." : run.cooldown > 5 ? " It's longer today because the run is longer." : ""
        return "Finish with a \(Int(run.cooldown)) minute walk, slower and slower, so your heart rate comes down gradually.\(reason)"
    }
}
