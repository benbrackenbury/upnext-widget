# Up Next

iOS 14 dropped Apple's Up Next widget, the one that listed your next few calendar events. This app brings it back for iPhone and iPad, and adds your timed reminders to the same list.

The rows copy the original's wording, text sizes and spacing, measured from a screenshot of it. I left out the header, title and icon.

## Screenshots

These use sample events, with the Home Screen set to Clear.

| Small | Medium | Large | Extra large portrait |
| --- | --- | --- | --- |
| <img src="docs/screenshots/small.jpg" width="200" alt="Small widget with a reminder and an event"> | <img src="docs/screenshots/medium.jpg" width="200" alt="Medium widget with a reminder and an event"> | <img src="docs/screenshots/large.jpg" width="200" alt="Large widget with four rows, driving time and a map"> | <img src="docs/screenshots/extra-large-portrait.jpg" width="200" alt="Extra large portrait widget with seven rows, driving time and a map"> |

Extra large on iPad:

<img src="docs/screenshots/extra-large-ipad.jpg" width="700" alt="Extra large iPad widget with six rows beside a map">

StandBy, on the left next to Apple's Calendar widget:

<img src="docs/screenshots/standby.jpg" width="500" alt="Up Next in StandBy with a reminder and an event">

## What it shows

The list runs to the end of tomorrow and includes:

- calendar events that haven't finished, including all-day ones
- reminders with a due time

It skips cancelled events, and reminders that are completed, overdue or have no time.

All-day events come first on their day. If they would fill every row, the last row goes to the next timed item instead.

## Widget sizes

| Size | Rows | Map and driving time |
| --- | --- | --- |
| Small, also used in StandBy | 2 | No |
| Medium | 2 | No |
| Large | 4 with a map, 6 without | Below the rows |
| Extra large, iPad | 6 | Beside the rows |
| Extra large portrait, iOS 27 and later | 8 | Below the rows |

The map and driving time are for the next timed event that has a location. The app itself shows the same list with no row limit.

## Widget settings

Touch and hold the Home Screen, then tap the widget. You can also touch and hold the widget and choose Edit Widget.

From there you can pick calendars, today vs today and tomorrow, reminders, all-day events, the map, and a small weather reading in the top right: the current temperature and a weather icon. Weather uses your location and stays off until you turn it on.

## Build and run

You need Xcode 27 or later. The app runs on iOS 17 and later.

1. Open `UpNext.xcodeproj`.
2. To run on a real device, pick your team under Signing & Capabilities for both the `UpNext` and `UpNextWidget` targets.
3. Run the `UpNext` scheme, and allow Calendar, Reminders and Location.
4. Add the Up Next widget from the Home Screen.

Location is used for driving time and, if you turn it on, the weather. Everything else works without it.

On the simulator, debug builds add a sample event and reminder for tomorrow the first time they run.

## Tests

```sh
xcodebuild test \
  -project UpNext.xcodeproj \
  -scheme UpNext \
  -destination 'platform=iOS Simulator,name=<simulator name>' \
  -testLanguage en -testRegion US
```

`xcrun simctl list devices available` lists the simulator names. Keep the US region, because one test expects times like "8:00 AM" and fails in regions with a 24-hour clock.

## Project layout

| Path | Contents |
| --- | --- |
| `Shared/` | Code for both the app and the widget. It loads events and reminders, picks and sorts them, and draws the rows. |
| `UpNext/` | The app, which asks for permissions and shows the full list. |
| `UpNextWidget/` | The widget, its sizes, its refresh timing and the Edit Widget settings. |
| `UpNextTests/` | Unit tests for the filtering, sorting and wording. |
| `project.yml` | The [XcodeGen](https://github.com/yonaskolb/XcodeGen) spec for the Xcode project. |

Change targets and build settings in `project.yml`, then run `xcodegen generate` and commit the result. Edits made to the project in Xcode are lost the next time someone runs it, including the signing team.

## Known limits

- iOS only draws glass behind a widget when the Home Screen is set to Clear or Tinted. The default look gets a plain white or dark grey background.
- The widget asks iOS for a refresh when an item starts or ends, at midnight, and at least every 30 minutes. iOS decides when that happens, so a calendar edit can take a while to appear. Opening the app refreshes the widget.
- Alarms from Clock are missing, because apps can't read them.
