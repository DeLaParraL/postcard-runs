#!/bin/bash
# Opens the built app on a simulator with each sample runner and saves a picture of each tab.
set -euo pipefail
mkdir -p screenshots
# Set ONLY to a pattern, such as 'opening|today', to take just those pictures.
wanted() { [[ -z "${ONLY:-}" || "$1" =~ $ONLY ]]; }
if [ "${1:-all}" != watch ]; then
app=$(find build/Build/Products/Debug-iphonesimulator -maxdepth 1 -name PostcardRuns.app)
id=$(plutil -extract CFBundleIdentifier raw "$app/Info.plist")
phone=$(xcrun simctl list devices available | grep -E '^ +iPhone' | grep -oE '[0-9A-F-]{36}' | head -1)
xcrun simctl boot "$phone" || true
xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl status_bar "$phone" override --time 9:41 || true
xcrun simctl install "$phone" "$app"
shot() {
  wanted "$1" || return 0
  name=$1; shift
  xcrun simctl launch --terminate-running-process "$phone" "$id" "$@" > /dev/null
  sleep 6
  xcrun simctl io "$phone" screenshot "screenshots/$name.png"
}
for second in 0 0.15 0.5 0.9 1.5; do shot "opening-$second" -sample freshMorning -opening "$second"; done
# A film of the opening, from tapping the icon to Today.
if wanted opening-film; then
  xcrun simctl terminate "$phone" "$id" || true
  xcrun simctl io "$phone" recordVideo --codec h264 --force screenshots/opening-film.mp4 &
  film=$!
  sleep 3
  xcrun simctl launch "$phone" "$id" -sample freshMorning > /dev/null
  sleep 6
  kill -INT "$film" && wait "$film" || true
fi
shot goal -sample firstDay
shot goal-bottom -sample firstDay -scroll bottom
shot about -sample firstDay -open about
shot health -sample firstDay -open health
shot health-bottom -sample firstDay -open health -scroll bottom
shot plan -sample experiencedRunner -open today -page plan
shot plan-bottom -sample experiencedRunner -open today -page plan -scroll bottom
for runner in firstDay casualRunner experiencedRunner; do
  shot "start-$runner" -sample "$runner" -open start
  shot "start-$runner-bottom" -sample "$runner" -open start -scroll bottom
done
shot today-experienced -sample experiencedRunner -open today
shot progress-experienced -sample experiencedRunner -open today -tab progress
shot today-run -sample freshMorning -time sunrise
shot today-day -sample freshMorning -time day
shot today-night -sample freshMorning -time night
shot vo2 -sample vo2Plan -page vo2
shot vo2-middle -sample vo2Plan -page vo2 -scroll middle
shot vo2-goal -sample experiencedRunner -open today -page vo2 -scroll middle
shot vo2-today -sample vo2Plan -time sunset
shot vo2-plan -sample vo2Plan -page plan
shot vo2-progress -sample vo2Plan -tab progress
shot vo2-lesson -sample vo2Plan -open vo2Lesson
shot build-lesson -sample vo2Plan -open buildLesson
shot breath-lesson -sample vo2Plan -open breathLesson
shot today-rest -sample tiredMorning
shot today-numbers -sample weekNine
for tab in progress postcards learn; do shot "$tab" -sample weekNine -tab "$tab"; done
shot numbers-bottom -sample weekNine -scroll bottom
for screen in checkIn planSent feedback stamp; do shot "$screen" -sample freshMorning -open "$screen"; done
shot rest-thanks -sample freshMorning -open rest
shot rest-done -sample freshMorning -open restDone
shot rest-gold -sample tiredMorning -open gold
shot path -sample experiencedRunner -open path
shot path-beginner -sample firstDay -open path
shot today-goal -sample experiencedRunner -open today -scroll bottom
shot refuel -sample freshMorning -open refuel
shot recap -sample freshMorning -open recap
shot recap-bottom -sample freshMorning -open recap -scroll bottom
shot heat-offer -sample freshMorning -scroll middle
shot heat-hot -sample freshMorning -heat 86 -hour 15
shot heat-too-hot -sample freshMorning -heat 100 -hour 12
shot heat-page -sample freshMorning -heat 92 -hour 11 -page heat
shot heat-page-bottom -sample freshMorning -heat 92 -hour 11 -page heat -scroll bottom
shot hard-run -sample freshMorning -heat 88 -open hardRun
shot hard-run-middle -sample freshMorning -heat 88 -open hardRun -scroll middle
shot feel -sample freshMorning -open getReady -page feel
shot feel-bottom -sample freshMorning -open getReady -page feel -scroll bottom
shot feel-hard -sample vo2Plan -open getReady -page feel
shot feel-ask -sample experiencedRunner -open getReadyToday -page feel
shot recap-middle -sample freshMorning -open recap -scroll middle
shot plan-sent-hard -sample vo2Plan -open planSent
shot cool-long -sample longRunDay
shot cool-long-sent -sample longRunDay -open planSent
shot cool-race-sent -sample raceDay -open planSent
shot cool-lesson -sample freshMorning -open coolDownLesson
shot work-change -sample weekNine -open changeRun
shot work-change-bottom -sample weekNine -open changeRun -scroll bottom
shot work-change-new -sample freshMorning -open changeRun -scroll bottom
shot work-short -sample weekNine -open short
shot work-half -sample weekNine -open secondHalf
shot work-play -sample weekNine -open play
shot work-hills -sample weekNine -open hills
shot work-pickups -sample weekNine -open pickups
shot work-step -sample easyRuns -scroll middle
shot work-stretch -sample freshMorning -open stretch
shot work-stretch-move -sample freshMorning -open stretch -move 4
shot work-strength-day -sample strengthDay
shot work-strength -sample strengthDay -open strength
for move in 1 2 3 4; do shot "work-move-$move" -sample strengthDay -open strength -move $move; done
shot work-easier -sample strengthDay -open strength -move 1 -easier YES
shot work-lesson -sample weekNine -open runsLesson
shot zones-lesson -sample freshMorning -open zonesLesson
shot then-now -sample weekNine -tab progress -scroll middle
shot routes-offer -sample weekNine -tab postcards -scroll middle
shot routes -sample collector -tab postcards -scroll middle
shot share-card -sample collector -tab postcards -share card
shot share-route -sample collector -tab postcards -share route
shot share-strava -sample collector -tab postcards -share route -scroll bottom
shot shoes -sample weekNine -open shoes
shot shoes-look -sample weekNine -open shoes -shoe first
shot shoes-add -sample weekNine -open shoes -shoe add
shot shoes-empty -sample freshMorning -open shoes
shot shoes-progress -sample weekNine -tab progress -scroll bottom
shot race-today -sample raceWeek
shot race -sample raceWeek -open race
shot race-middle -sample raceWeek -open race -scroll middle
shot race-bottom -sample raceWeek -open race -scroll bottom
shot race-add -sample weekNine -open race
shot race-day-today -sample raceDay
shot race-day -sample raceDay -open race
shot race-finish -sample raceDay -open raceFinish
shot fuel-line -sample longRunDay -open getReady
shot ready -sample freshMorning -open getReady
shot today-sunset -sample freshMorning -time sunset -scroll bottom
shot fuel-guide -sample longRunDay -open getReady -page fuel
shot refuel-lesson -sample freshMorning -open refuelLesson
shot support-message -sample toughWeek -scroll bottom
shot support -sample toughWeek -open support
shot support-slow -sample toughWeek -open support -topic slow
shot support-talk -sample toughWeek -open support -topic hardTime
shot lesson -sample tiredMorning -open lesson
shot cards -sample collector -tab postcards
shot cards-front -sample collector -tab postcards -card front
shot cards-back -sample collector -tab postcards -card back
shot stamps -sample collector -tab postcards -collection stamps
shot stamps-new -sample firstDay -open today -tab postcards -collection stamps
shot secrets -sample collector -tab postcards -scroll bottom
shot stamps-bottom -sample collector -tab postcards -collection stamps -scroll bottom
shot treadmill-sent -sample freshMorning -treadmill YES -open planSent
shot treadmill-recap -sample freshMorning -treadmill YES -open recap -scroll middle
shot treadmill-today -sample freshMorning -treadmill YES -open getReady
shot recap-route -sample collector -open recap -scroll middle
# These two only open in December and January.
shot year -sample collector -tab postcards -year YES
shot year-share -sample collector -tab postcards -year YES -scroll bottom
# The largest everyday text size, to check that nothing is cut off.
xcrun simctl ui "$phone" content_size accessibility-large
shot large-text-start -sample experiencedRunner -open start
shot large-text-today -sample freshMorning
shot large-text-numbers -sample weekNine
xcrun simctl ui "$phone" content_size large
fi

# The Watch app shows its sample plan in the simulator.
watch=$(xcrun simctl list devices available | grep -E '^ +Apple Watch' | grep -oE '[0-9A-F-]{36}' | head -1 || true)
watchapp=$(find build/Build/Products -maxdepth 2 -path '*watchsimulator/PostcardRunsWatch.app' | head -1)
if wanted watch && [ -n "$watch" ] && [ -n "$watchapp" ]; then
  xcrun simctl boot "$watch" || true
  xcrun simctl bootstatus "$watch" -b > /dev/null
  xcrun simctl install "$watch" "$watchapp"
  watchid=$(plutil -extract CFBundleIdentifier raw "$watchapp/Info.plist")
  watchshot() {
    name=$1; shift
    xcrun simctl launch --terminate-running-process "$watch" "$watchid" "$@" > /dev/null
    sleep 8
    xcrun simctl io "$watch" screenshot "screenshots/$name.png"
  }
  watchshot watch
  watchshot watch-again
  for zone in moves easy easeOff walk feel; do watchshot "watch-$zone" -zone "$zone"; done
  watchshot watch-alerts -alerts YES
else
  echo "No Watch simulator here, so there is no Watch picture."
fi

# Smaller files are plenty for looking at.
for picture in screenshots/*.png; do sips -Z 1300 "$picture" > /dev/null; done
