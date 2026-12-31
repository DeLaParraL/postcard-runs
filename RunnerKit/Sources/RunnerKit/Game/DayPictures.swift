import Foundation

/// The picture on a day's stamp. Every day of the year has its own.
public struct DayPicture: Equatable, Sendable {
    /// The picture's name in the asset catalog.
    public var art: String
    public var name: String
    public var isHoliday: Bool
    /// 0 for winter to 3 for fall.
    public var season: Int
    /// Which of the season's three color pairs stands out best behind this picture.
    public var colors: Int
}

/// Works out each day's picture from the date alone, so nothing extra is saved with a stamp.
/// Changing a line here changes that day's stamp in everyone's collection.
public enum DayPictures {
    public static func picture(on day: Day) -> DayPicture {
        let date = Day.utc.dateComponents([.year, .month, .day], from: day.date)
        let (month, number) = (date.month!, date.day!)
        var picture = table[month - 1][number - 1]
        if !fixedFirst.contains(month * 100 + number), let holiday = movingHoliday(on: day) {
            (picture.art, picture.name, picture.isHoliday) = ("day-" + holiday.art, holiday.name, true)
        }
        return picture
    }

    /// All 366 pictures, by month.
    static let table: [[DayPicture]] = stride(from: 0, to: year.count, by: 2).enumerated().map { index, start in
        let colors = year[start].compactMap(\.wholeNumberValue)
        return year[start + 1].components(separatedBy: ", ").enumerated().map { day, entry in
            let parts = entry.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: "=")
            let plain = parts[0].replacingOccurrences(of: "-", with: " ")
            return DayPicture(art: "day-" + parts[0], name: parts.count > 1 ? parts[1] : plain.prefix(1).uppercased() + plain.dropFirst(),
                              isHoliday: holidays.contains((index + 1) * 100 + day + 1), season: (index + 1) % 12 / 3, colors: colors[day])
        }
    }

    // MARK: Holidays

    /// Holidays and awareness days with the same date every year, as month times 100 plus day.
    static let holidays: Set<Int> = [101, 202, 214, 229, 308, 314, 317, 320, 322, 401, 422, 505, 605, 608, 619, 621, 628, 701, 704, 720, 729, 730,
                                     808, 810, 812, 826, 919, 921, 922, 927, 1001, 1004, 1005, 1009, 1031, 1111, 1221, 1224, 1225, 1226, 1231]
    /// These keep their own stamp even when a moving holiday lands on them.
    private static let fixedFirst: Set<Int> = [101, 619, 704, 1031, 1111, 1224, 1225, 1226, 1231]

    /// Holidays whose date changes. The ones tied to the moon can differ by a day from place to place.
    static func movingHoliday(on day: Day) -> (art: String, name: String)? {
        let date = Day.utc.dateComponents([.year, .month, .day, .weekday], from: day.date)
        let (year, month, number, weekday) = (date.year!, date.month!, date.day!, date.weekday!)
        let week = (number - 1) / 7 + 1
        switch (month, weekday, week) {
        case (1, 2, 3): return ("dove", "Martin Luther King Jr. Day")
        case (5, 1, 2): return ("rose", "Mother's Day")
        case (5, 2, _) where number > 24: return ("white-flower", "Memorial Day")
        case (6, 4, 1): return ("running-shoe", "Global Running Day")
        case (6, 1, 3): return ("necktie", "Father's Day")
        case (9, 2, 1): return ("toolbox", "Labor Day")
        case (11, 5, 4): return ("turkey", "Thanksgiving")
        default: break
        }
        if easter(year) == (month, number) { return ("hatching-chick", "Easter") }
        if diwali[year] == month * 100 + number { return ("diya-lamp", "Diwali") }
        if (1...2).contains(month), on(day, chinese) == (1, 1) { return ("red-envelope", "Lunar New Year") }
        if (9...10).contains(month), on(day, hebrew) == (1, 1) { return ("honey-pot", "Rosh Hashanah") }
        if [11, 12, 1].contains(month), isHanukkahStamp(day) { return ("menorah", "Hanukkah") }
        if on(day, islamic) == (10, 1) { return ("crescent-moon", "Eid al-Fitr") }
        return nil
    }

    /// The first of Hanukkah's eight days that isn't already another holiday, so it never goes missing.
    private static func isHanukkahStamp(_ day: Day) -> Bool {
        guard let first = (0..<8).map({ day.adding(-$0) }).first(where: { on($0, hebrew) == (3, 25) }) else { return false }
        return (0..<8).map { first.adding($0) }.first { !fixedFirst.contains(monthDay($0)) } == day
    }

    static func monthDay(_ day: Day) -> Int {
        let date = Day.utc.dateComponents([.month, .day], from: day.date)
        return date.month! * 100 + date.day!
    }

    // Kept, because making a calendar is slow.
    private static let chinese = calendar(.chinese), hebrew = calendar(.hebrew), islamic = calendar(.islamicUmmAlQura)
    private static func calendar(_ identifier: Calendar.Identifier) -> Calendar {
        var calendar = Calendar(identifier: identifier)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    private static func on(_ day: Day, _ calendar: Calendar) -> (Int, Int) {
        // Noon, so the day is the same in every calendar.
        let date = calendar.dateComponents([.month, .day], from: day.date.addingTimeInterval(43_200))
        return date.isLeapMonth == true ? (0, 0) : (date.month ?? 0, date.day ?? 0)
    }

    /// The Western date of Easter, from the anonymous Gregorian method.
    static func easter(_ year: Int) -> (Int, Int) {
        let a = year % 19, b = year / 100, c = year % 100
        let h = (19 * a + b - b / 4 - (b - (b + 8) / 25 + 1) / 3 + 15) % 30
        let l = (32 + 2 * (b % 4) + 2 * (c / 4) - h - c % 4) % 7
        let m = (a + 11 * h + 22 * l) / 451
        let n = h + l - 7 * m + 114
        return (n / 31, n % 31 + 1)
    }

    /// Diwali has no built-in calendar on older iPhones, so its dates are listed.
    private static let diwali = [2026: 1108, 2027: 1029, 2028: 1017, 2029: 1105, 2030: 1026, 2031: 1114, 2032: 1102, 2033: 1022, 2034: 1110, 2035: 1030]

    /// For each month: the color pair for every day, then every day's picture. A name follows "=" where the file name isn't enough.
    private static let year: [String] = [
        // January
        "0120201202121201020121010201202", """
        confetti-ball=New Year's Day, snowflake, gloves, ice-skate, hot-beverage=Hot drink, \
        compass, polar-bear, scarf, night-with-stars=Starry night, penguin, \
        teapot, mountain, socks=Warm socks, owl, puzzle-piece, \
        skis, open-book, snow-capped-mountain=Snowy peak, cloud-with-snow=Snow cloud, coat=Winter coat, \
        glowing-star, ice=Ice cube, house-with-garden=Cozy house, yarn, wolf, \
        telescope, curling-stone, seal, snowboarder, steaming-bowl=Warm soup, \
        shooting-star
        """,
        // February
        "01101202012010201201201202021", """
        rocket, sun-behind-cloud=Groundhog Day, sewing-needle=Needle and thread, ringed-planet, tangerine, \
        heart-with-ribbon, balloon, camera, musical-notes, key, \
        pancakes, film-frames=Film strip, ribbon, love-letter=Valentine's Day, chocolate-bar, \
        two-hearts, cat, satellite, violin, teddy-bear, \
        otter, crown, croissant, fox, ice-hockey, \
        monkey-face=Monkey, swan, magic-wand, frog=Leap Day
        """,
        // March
        "0121201202120120201120210121201", """
        seedling=First sprout, cloud-with-rain=Rain cloud, rabbit, umbrella-with-rain-drops=Rainy day umbrella, potted-plant, \
        wind-face=March wind, ewe=Sheep, bouquet=International Women's Day, duck, kite, \
        bicycle, bird=Songbird, books, pie=Pi Day, toothbrush, \
        green-apple, shamrock=Saint Patrick's Day, rainbow, snail, cherry-blossom=Hello spring, \
        nest-with-eggs, droplet=World Water Day, herb, tulip, guitar, \
        lady-beetle=Ladybug, performing-arts=Theater masks, butterfly, leafy-green, baseball, \
        hedgehog
        """,
        // April
        "011020212120112120212012012102", """
        disguised-face=April Fools' Day, hyacinth, umbrella, paintbrush, turtle, \
        strawberry, running-shirt, honeybee, sun-behind-rain-cloud=Sunshower, goat, \
        flute, rock, flying-disc, artist-palette, blossom, \
        cupcake, old-key, fountain-pen, lime, parrot, \
        feather, globe-showing-americas=Earth Day, open-mailbox-with-raised-flag=Mailbox, crayon, panda, \
        microscope, sauropod=Long-necked dinosaur, sailboat, wrench, parachute
        """,
        // May
        "0201202120120120121210121020120", """
        sunflower, cherries, tent, deer, maracas=Cinco de Mayo, \
        hiking-boot, world-map, bug=Caterpillar, camel, lemon, \
        trumpet, basket, kick-scooter, unicorn, person-climbing=Climber, \
        four-leaf-clover, lotus, national-park, ballet-shoes, motor-scooter=Scooter, \
        skateboard, peacock, tennis, hibiscus, ferris-wheel, \
        tropical-fish, canoe, backpack, soccer-ball, cactus, \
        lizard
        """,
        // June
        "121012120121012012011012020110", """
        sunrise, sunglasses, beach-with-umbrella, ice-cream, deciduous-tree=World Environment Day, \
        kiwi-fruit, pineapple, water-wave=World Oceans Day, dolphin, taco, \
        palm-tree, desert-island, goggles=Swim goggles, spiral-shell, roller-skate, \
        crab, peach, wheel, star=Juneteenth, hot-pepper, \
        sun-with-face=Hello summer, cup-with-straw=Cold drink, flamingo, camping=Campsite, bucket, \
        video-game=Game controller, person-surfing=Surfer, rainbow-flag=Pride Day, octopus, passenger-ship=Ocean liner
        """,
        // July
        "1101201101121201021120111212110", """
        maple-leaf=Canada Day, soft-ice-cream=Soft serve, popcorn, fireworks=Independence Day, watermelon, \
        fish, coconut, blowfish, motor-boat, squid, \
        mango, lobster, basketball, roller-coaster, shark, \
        yo-yo, minibus=Road trip van, shorts, ring-buoy=Life ring, full-moon=Moon Day, \
        thong-sandal=Flip-flop, cricket, hamster, sun=High summer, shaved-ice, \
        gorilla, speedboat, volcano, tiger-face=Tiger Day, handshake=Friendship Day, \
        billed-cap=Sun cap
        """,
        // August
        "1120120111020101210121121120110", """
        bubbles, boomerang, diving-mask, bowling, sunrise-over-mountains=Mountain sunrise, \
        blueberries, playground-slide, cat-face=Cat Day, lotion-bottle=Sunscreen, lion=Lion Day, \
        small-airplane=Small plane, elephant=Elephant Day, melon, ear-of-corn, fishing-pole, \
        carousel-horse, jellyfish, helicopter, camera-with-flash, coral, \
        grapes, flashlight, llama, cloud, banjo, \
        dog-face=Dog Day, whale, badminton, comet, kangaroo, \
        alarm-clock
        """,
        // September
        "101102021010120101012121012021", """
        pencil, spiral-notepad, bus=School bus, abacus, scissors, \
        red-apple, milky-way, rooster, giraffe, bell, \
        candle=Candlelight, microphone, straight-ruler, chestnut, koala, \
        volleyball, laptop, light-bulb, pirate-flag=Pirate Day, robot, \
        peace-symbol=Day of Peace, fallen-leaf=Hello fall, pear, mushroom, gem-stone, \
        bread, luggage=World Tourism Day, saxophone, doughnut, scroll
        """,
        // October
        "0201220101101121201012012200101", """
        musical-score=Music Day, racing-car, tractor, paw-prints=Animal Day, graduation-cap=Teachers' Day, \
        wood, american-football, leaf-fluttering-in-wind=Leaf in the wind, envelope=Post Day, carrot, \
        spider-web, mouse-face=Mouse, jar=Jam jar, waffle, metro=Subway train, \
        sandwich, evergreen-tree=Pine tree, radio, pretzel, raccoon, \
        red-paper-lantern=Paper lantern, moose, magnifying-glass-tilted-left=Magnifying glass, flying-saucer, black-cat, \
        spider, bat, crystal-ball, broom=Broomstick, ghost, \
        jack-o-lantern=Halloween
        """,
        // November
        "020212012010122012010210210202", """
        t-rex=T. rex, joystick, cheese-wedge, ping-pong, castle, \
        hot-springs, bison, chess-pawn, drum, bear, \
        military-medal=Veterans Day, classical-building, sloth, dna, eagle, \
        cookie, trophy, clapper-board, nesting-dolls, bullet-train, \
        television, musical-keyboard, potato, fork-and-knife-with-plate=Family table, top-hat, \
        beaver, mirror-ball, locomotive, hut, watch
        """,
        // December
        "0121202101210120202120201201010", """
        bagel, package, snowman-without-snow=Snowman, thread=Spool of thread, sled, \
        horse, cityscape-at-dusk=City at dusk, bellhop-bell, skier, candy, \
        mount-fuji, zebra, accordion, hippopotamus, wind-chime, \
        glasses, goose, nut-and-bolt, chipmunk, postbox, \
        snowman=Hello winter, dragon-face=Dragon, mammoth, wrapped-gift=Christmas Eve, christmas-tree=Christmas Day, \
        long-drum=Kwanzaa begins, telephone, fountain, person-running=Runner, hourglass-not-done=Hourglass, \
        party-popper=New Year's Eve
        """,
    ]
}

extension Stamp {
    public var picture: DayPicture { DayPictures.picture(on: day) }
}
