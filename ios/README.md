# syss.la for iPhone

Tracks billable hours per customer and project: a start/stop timer that also shows on
the lock screen, a calendar, and what to invoice each month. The data is stored on the
iPhone and syncs through your private iCloud. Rates and amounts are hidden until you
unlock them with Face ID, Touch ID or your passcode.

- `Syssla/`: the SwiftUI app
- `SysslaWidgets/`: the running timer on the lock screen and in the Dynamic Island
- `Shared/`: what the app and the widget both use
- `SysslaCore/`: data, storage and reports, as a Swift package without any UI

## Run it

You need Xcode 26 or later. The app runs on iOS 18 and later.

1. Open `Syssla.xcodeproj`.
2. To run on your own iPhone, choose your team under **Signing & Capabilities**,
   for both the `Syssla` and the `SysslaWidgets` target.
   iCloud needs a paid Apple Developer membership. Xcode creates the container
   `iCloud.com.arnellconsulting.syssla` for you.
3. Press **Run**.

To try the app with sample data, add the launch argument `-demoData YES`. Nothing
is saved in that mode, and showing amounts does not ask for Face ID.

## Test it

```bash
cd ios/SysslaCore
swift test
```

The tests also run on Linux, except those of the database.

## Before a release

The iCloud database starts in Apple's development environment. Before the first
TestFlight or App Store version, open the container in the
[CloudKit Console](https://icloud.developer.apple.com) and choose **Deploy Schema
Changes**. Otherwise released apps can't sync. Do the same after changing a model.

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
