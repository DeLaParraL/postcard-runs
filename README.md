# Postcard Runs

An iPhone and Apple Watch app for people starting to run. Each morning it suggests one thing, a run, a walk, strength or rest, and says why. Following the advice earns stamps, and five stamps make a postcard. "Postcard Runs" is a working name.

## Run it

You need a Mac with Xcode 26 or later.

1. Open `PostcardRuns.xcodeproj`.
2. Choose the **PostcardRuns** scheme and any iPhone simulator, then press Run.

The Simulator has no Watch data, so it uses made-up runners. To switch runner, choose **Product > Scheme > Edit Scheme > Run > Arguments** and add `-sample` followed by `firstDay`, `freshMorning`, `tiredMorning` or `weekNine`. After you tap Send to Watch, a debug button lets you pretend you finished the run.

## Run it on your own iPhone and Watch

1. In `Config/Base.xcconfig`, change `APP_ID` to something of your own, such as `com.yourname.postcardruns`.
2. In Xcode, select each of the three targets, open **Signing & Capabilities** and choose your team.
3. Choose your iPhone and press Run. The Watch app installs with it.

## Turn on the weather

Hot day tips use Apple's WeatherKit, which is included in the paid Apple Developer Program for up to 500,000 requests a month. On [Apple's identifiers page](https://developer.apple.com/account/resources/identifiers/list), open your app's ID and turn on **WeatherKit** under both **Capabilities** and **App Services**. It can take a while to start working. Without a paid membership, delete `com.apple.developer.weatherkit` from `Config/App.entitlements`, and the rest of the app still works.

## Turn on iCloud sync

This needs a paid Apple Developer membership. In `Config/Base.xcconfig`, set `ICLOUD_SYNC = YES` and switch `APP_ENTITLEMENTS` to the second file. In Xcode, check that the iCloud container exists under **Signing & Capabilities**. Before releasing, deploy the database schema to production in Apple's CloudKit Console.

## Where things are

| Folder | What is in it |
| --- | --- |
| `RunnerKit` | The shared core: models, rules, stamps, lessons and view models. No Apple-only code, so its tests run anywhere with `swift test`. |
| `App` | The iPhone screens, and the services that talk to Health, the Watch and saved data |
| `Watch`, `Widget` | The Watch app and the Home Screen widget |
| `Shared` | Code used by more than one target |
| `Assets`, `Tools` | Artwork, and the scripts that draw it and write the project file |

Every number the rules use is in `RunnerKit/Sources/RunnerKit/Rules/GuidanceSettings.swift`. Start with [the code guide](docs/CODE-GUIDE.md) to learn how it fits together.

## Before the App Store

- [ ] A running coach or sports clinician reviews the rules, the lessons and the safety wording
- [ ] Try it for at least two weeks on a real Watch
- [ ] Choose a final name and check that nobody else uses it
- [ ] Join the Apple Developer Program
- [ ] Put a privacy policy online, using [the draft](docs/PRIVACY.md), and link it in App Store Connect
- [ ] Keep the listing free of other products' names

The typeface is Barlow Condensed, under the SIL Open Font License in `Assets/Fonts/OFL.txt`.

The pictures on the stamps, and some objects on the postcards, are from [Fluent Emoji](https://github.com/microsoft/fluentui-emoji) by Microsoft, under the MIT License. The notice is in the app under Settings, How it works, and in `Tools/art/days/LICENSE`.
