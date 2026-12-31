import Foundation

/// A closer look at one run, read from Health only when its recap opens and never saved.
public struct RunDetail: Equatable, Sendable {
    public struct Beat: Identifiable, Equatable, Sendable {
        public var id: Int { minute }
        /// Minutes since the run began.
        public var minute: Int
        public var rate: Double
        public init(minute: Int, rate: Double) {
            self.minute = minute
            self.rate = rate
        }
    }

    /// The average for each minute. A minute the Watch missed is left out.
    public var heartRate: [Beat]
    public var averageHeartRate: Double?
    public var highestHeartRate: Double?
    /// The weather the Watch saved with an outdoor run.
    public var conditions: Conditions?
    public var isIndoor = false
    /// Halfway through the run, to find its hour in today's forecast.
    public var middle: Date?

    public init(heartRate: [Beat] = [], averageHeartRate: Double? = nil, highestHeartRate: Double? = nil) {
        self.heartRate = heartRate
        self.averageHeartRate = averageHeartRate
        self.highestHeartRate = highestHeartRate
    }
}
