import Foundation

/// One place on a run. It is used once to draw a line and never saved.
public struct RoutePoint: Equatable, Sendable {
    public var latitude: Double
    public var longitude: Double
    public init(latitude: Double, longitude: Double) {
        self.latitude = latitude
        self.longitude = longitude
    }
}

/// The shape of a run, ready to draw, with nothing left that says where it was.
///
/// People often run from home, and a postcard is made to be shared. So both ends are cut off,
/// there is no map behind the line, and the coordinates are thrown away here.
public struct RouteArt: Equatable, Sendable {
    /// Meters removed from each end.
    static let hiddenEnds = 200.0          // guess
    static let shortest = 400.0            // guess: less than this is a squiggle, not a route
    static let pointCount = 160

    public struct Point: Equatable, Sendable {
        public var x: Double
        public var y: Double
    }
    /// From 0 to 1 both ways, with 0 at the top left. The longer side fills the space.
    public let points: [Point]

    public init?(_ route: [RoutePoint]) {
        guard let start = route.first else { return nil }
        // Flat meters around the start. Over a run's distance the Earth's curve doesn't show.
        let perDegree = 111_320.0, squeeze = cos(start.latitude * .pi / 180)
        var line: [(x: Double, y: Double)] = []
        for place in route where place.latitude.isFinite && place.longitude.isFinite {
            var east = place.longitude - start.longitude
            if east > 180 { east -= 360 } else if east < -180 { east += 360 }
            let point = (x: east * perDegree * squeeze, y: (start.latitude - place.latitude) * perDegree)
            // Standing still adds nothing to the picture.
            if let last = line.last, hypot(point.x - last.x, point.y - last.y) < 1 { continue }
            line.append(point)
        }
        guard line.count > 2 else { return nil }
        var along = [0.0]
        for (a, b) in zip(line, line.dropFirst()) { along.append(along.last! + hypot(b.x - a.x, b.y - a.y)) }
        let length = along.last! - 2 * Self.hiddenEnds
        guard length >= Self.shortest else { return nil }

        // Even steps along the route, so a slow part isn't drawn heavier than a fast one.
        // Anything near either real end is dropped too, because a route can wind back past the front door.
        let ends = [line.first!, line.last!]
        var index = 1
        var even: [(x: Double, y: Double)] = []
        for step in 0..<Self.pointCount {
            let target = Self.hiddenEnds + length * Double(step) / Double(Self.pointCount - 1)
            while index < line.count - 1, along[index] < target { index += 1 }
            let share = (target - along[index - 1]) / max(along[index] - along[index - 1], 0.001)
            even.append((line[index - 1].x + (line[index].x - line[index - 1].x) * share, line[index - 1].y + (line[index].y - line[index - 1].y) * share))
        }
        while let first = even.first, ends.contains(where: { hypot(first.x - $0.x, first.y - $0.y) < Self.hiddenEnds / 2 }) { even.removeFirst() }
        while let last = even.last, ends.contains(where: { hypot(last.x - $0.x, last.y - $0.y) < Self.hiddenEnds / 2 }) { even.removeLast() }
        guard even.count > 10 else { return nil }

        // A little smoothing, because GPS wobbles by several meters.
        let smooth = even.indices.map { i -> (x: Double, y: Double) in
            let near = even[max(0, i - 2)...min(even.count - 1, i + 2)]
            return (near.reduce(0) { $0 + $1.x } / Double(near.count), near.reduce(0) { $0 + $1.y } / Double(near.count))
        }
        let left = smooth.map(\.x).min()!, right = smooth.map(\.x).max()!, top = smooth.map(\.y).min()!, bottom = smooth.map(\.y).max()!
        let size = max(right - left, bottom - top)
        guard size > 20 else { return nil }
        let padX = (1 - (right - left) / size) / 2, padY = (1 - (bottom - top) / size) / 2
        points = smooth.map { Point(x: padX + ($0.x - left) / size, y: padY + ($0.y - top) / size) }
    }
}
