import Foundation

/// One move on the iPhone, with pictures and an easier version.
public struct Exercise: Identifiable, Equatable, Sendable {
    public struct Version: Equatable, Sendable {
        /// One step in each line, in the order to do them.
        public var steps: [String]
        /// One picture for a hold, or the start and the end of a movement.
        public var poses: [MovePose]
    }

    public var id: String
    public var name: String
    /// How much to do, such as "About 10, slowly".
    public var amount: String
    public var usual: Version
    /// Every strength move has one.
    public var easier: Version?

    // MARK: Before a run

    /// Moving stretches, in the order they are done. The amounts come from Yale Medicine; the time for each is a guess.
    public static let stretches = [
        Exercise(id: "arm-swings", name: "Arm swings", amount: "Keep them loose",
                 usual: .init(steps: ["Stand tall and open your arms wide.", "Swing them across your chest, then open again."], poses: MovePose.armSwing)),
        Exercise(id: "leg-forward", name: "Leg swings", amount: "About 10 each leg",
                 usual: .init(steps: ["Hold on to something steady.", "Swing one leg forward and back with a soft knee.", "Switch legs halfway."], poses: MovePose.legForward)),
        Exercise(id: "leg-side", name: "Side leg swings", amount: "About 10 each leg",
                 usual: .init(steps: ["Hold on and face forward.", "Swing one leg out, then across your body.", "Switch legs halfway."], poses: MovePose.legSide)),
        Exercise(id: "side-lunges", name: "Side lunges", amount: "About 10 each side",
                 usual: .init(steps: ["Stand with your feet wide.", "Bend one knee and sit toward that side. Keep the other leg straight.", "Push back and change sides."], poses: MovePose.sideLunge)),
        Exercise(id: "knee-hugs", name: "Walking knee hugs", amount: "Hold each for 3 seconds",
                 usual: .init(steps: ["Take a step and hug the other knee toward your chest.", "Let go, step forward and change legs."], poses: MovePose.kneeHug)),
    ]

    // MARK: Strength

    static let squat = Exercise(id: "squat", name: "Squats", amount: "About 10, slowly",
        usual: .init(steps: ["Feet as wide as your hips, arms in front.", "Sit back and down, with your knees in line with your toes.", "Press through your whole foot to stand."], poses: MovePose.squat),
        easier: .init(steps: ["Stand in front of a steady chair.", "Sit down slowly until you touch it.", "Stand up again. Use your hands if you need to."], poses: MovePose.squatEasier))
    static let bentCalf = Exercise(id: "calf-bent", name: "Bent knee calf raises", amount: "About 10, slowly",
        usual: .init(steps: ["Stand with your knees a little bent.", "Lift your heels and keep your knees bent.", "Lower slowly."], poses: MovePose.calfBent),
        easier: .init(steps: ["Put your hands on a wall.", "Lift your heels only as high as feels okay.", "Lower slowly."], poses: MovePose.calfBentEasier))
    static let bridge = Exercise(id: "bridge", name: "Hip lifts", amount: "About 10, slowly",
        usual: .init(steps: ["Lie on your back with your knees bent.", "Squeeze your seat and lift your hips until your body is one straight line.", "Lower slowly."], poses: MovePose.bridge),
        easier: .init(steps: ["Lie on your back with your knees bent.", "Lift your hips just a little way.", "Pause, then lower slowly."], poses: MovePose.bridgeEasier))
    static let plank = Exercise(id: "plank", name: "Plank", amount: "Hold, and keep breathing",
        usual: .init(steps: ["Elbows under your shoulders, toes on the floor.", "Make one straight line from head to heels.", "Rest as soon as your hips drop."], poses: MovePose.plank),
        easier: .init(steps: ["Elbows under your shoulders, knees on the floor.", "Make one straight line from head to knees.", "Rest whenever you need to."], poses: MovePose.plankEasier))
    static let stepUp = Exercise(id: "step-up", name: "Step ups", amount: "About 5 each leg, slowly",
        usual: .init(steps: ["Put your whole foot on a low, steady step.", "Press through that foot to stand up on it.", "Step down slowly. Switch legs halfway."], poses: MovePose.stepUp),
        easier: .init(steps: ["Use the bottom stair and hold the rail.", "Press up through your whole foot.", "Step down slowly. Switch legs halfway."], poses: MovePose.stepUpEasier))
    static let sideLeg = Exercise(id: "side-leg", name: "Side leg raises", amount: "About 5 each side, slowly",
        usual: .init(steps: ["Lie on your side in one straight line.", "Lift your top leg without rolling back.", "Lower slowly. Switch sides halfway."], poses: MovePose.sideLeg),
        easier: .init(steps: ["Lie on your side in one straight line.", "Lift your top leg only a little.", "Lower slowly. Switch sides halfway."], poses: MovePose.sideLegEasier))
    static let calf = Exercise(id: "calf", name: "Calf raises", amount: "About 10, slowly",
        usual: .init(steps: ["Stand tall with straight legs.", "Lift your heels as high as you can.", "Lower slowly."], poses: MovePose.calf),
        easier: .init(steps: ["Put your hands on a wall.", "Lift your heels only as high as feels okay.", "Lower slowly."], poses: MovePose.calfEasier))
    static let sidePlank = Exercise(id: "side-plank", name: "Side plank", amount: "Hold, and keep breathing",
        usual: .init(steps: ["Lie on your side with your elbow under your shoulder.", "Lift your hips into one straight line.", "Switch sides halfway."], poses: MovePose.sidePlank),
        easier: .init(steps: ["Bend your knees and keep them on the floor.", "Lift your hips into a line from head to knees.", "Switch sides halfway."], poses: MovePose.sidePlankEasier))
    static let balance = Exercise(id: "balance", name: "One leg balance", amount: "Hold, and keep breathing",
        usual: .init(steps: ["Stand beside a wall and touch it with one hand.", "Lift one foot and stand tall.", "Switch legs halfway."], poses: MovePose.balance),
        easier: .init(steps: ["Put both hands on the wall.", "Keep the toes of one foot on the floor.", "Switch legs halfway."], poses: MovePose.balanceEasier))
}

/// Fifteen minutes: four moves, three times around. Exercises follow hospital advice for runners; the timing is a guess.
public struct StrengthRoutine: Identifiable, Equatable, Sendable {
    public var id: String { name }
    public var name: String
    public var needs: String
    public var moves: [Exercise]

    public static let rounds = 3
    /// The two take turns. From 65, balance work takes the place of the side plank.
    public static func next(done: Int, balance: Bool) -> StrengthRoutine {
        done.isMultiple(of: 2)
            ? StrengthRoutine(name: "Strong legs", needs: "Some floor space. A chair and a wall for the easier versions.", moves: [Exercise.squat, .bentCalf, .bridge, .plank])
            : StrengthRoutine(name: "Steady hips", needs: "Some floor space and a low, steady step, such as a stair.", moves: [Exercise.stepUp, .sideLeg, .calf, balance ? .balance : .sidePlank])
    }
}

/// Counts a runner through moves and rests. It has no clock of its own, so a test can run it in an instant.
public struct MoveSession: Equatable, Sendable {
    public let moves: [Exercise]
    public let rounds: Int
    public let work: Int
    public let rest: Int
    /// Counts every move in every round.
    public private(set) var index = 0
    public private(set) var isResting = false
    public private(set) var isFinished = false
    public private(set) var secondsLeft: Int
    public var isPaused = false

    public init(moves: [Exercise], rounds: Int, work: Int, rest: Int) {
        (self.moves, self.rounds, self.work, self.rest) = (moves, rounds, work, rest)
        secondsLeft = work
    }
    public static let stretches = MoveSession(moves: Exercise.stretches, rounds: 1, work: 40, rest: 5)
    public init(_ routine: StrengthRoutine) { self.init(moves: routine.moves, rounds: StrengthRoutine.rounds, work: 40, rest: 35) }

    private var count: Int { moves.count * rounds }
    /// The move being done, or the one coming up during a rest.
    public var move: Exercise { moves[index % moves.count] }
    public var round: Int { index / moves.count + 1 }
    public var number: Int { index % moves.count + 1 }
    public var minutes: Int { Int((Double(count * work + (count - 1) * rest) / 60).rounded(.up)) }
    /// Stopping after one round still counts as today's strength.
    public var canFinishEarly: Bool { index >= moves.count }
    public var fraction: Double { 1 - Double(secondsLeft) / Double(isResting ? rest : work) }

    public mutating func tick() {
        guard !isPaused, !isFinished else { return }
        secondsLeft -= 1
        if secondsLeft <= 0 { advance() }
    }

    /// Goes to the next thing: a rest after a move, or a move after a rest.
    public mutating func advance() {
        if isResting {
            (isResting, secondsLeft) = (false, work)
        } else if index + 1 >= count {
            (isFinished, secondsLeft) = (true, 0)
        } else {
            index += 1
            (isResting, secondsLeft) = (true, rest)
        }
    }

    public mutating func back() {
        // A move that has only just started goes to the one before it. Otherwise this one starts over.
        if isResting || (!isFinished && secondsLeft > work - 3) { index = max(0, index - 1) }
        (isResting, isFinished, secondsLeft) = (false, false, work)
    }
}
