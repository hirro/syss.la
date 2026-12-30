# syss.la for iPhone

Tracks billable hours per customer and project: a start/stop timer, entries you
can edit, and a monthly report. The data is stored on the iPhone, in a SwiftData
database. Rates and amounts are hidden until you unlock them with Face ID, Touch ID
or your passcode.

- `Syssla/`: the SwiftUI app
- `SysslaCore/`: data, storage and reports, as a Swift package without any UI

## Run it

You need Xcode 26 or later. The app runs on iOS 18 and later.

1. Open `Syssla.xcodeproj`.
2. To run on your own iPhone, choose your team under **Signing & Capabilities**.
3. Press **Run**.

To try the app with sample data, add the launch argument `-demoData YES`. Nothing
is saved in that mode.

## Test it

```bash
cd ios/SysslaCore
swift test
```

The tests also run on Linux, except those of the database.

## Billable time

- An entry's stored duration is what is billed. It is `end - start`, rounded to the
  nearest minute.
- An entry belongs to the month in which it started, in the time zone of the iPhone.
- The amount per customer and month is the total minutes / 60 × the hourly rate,
  rounded once to two decimals, excluding VAT.

## Coming from the Expo app

This app has the same bundle identifier, so it replaces the Expo app on your iPhone.
It starts empty and does not read the old app's data. What the old app synced stays
in its GitHub repository.
