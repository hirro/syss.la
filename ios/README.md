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

## Release it

iCloud has a development and a production environment. Versions you run from Xcode use the
first one, TestFlight and App Store versions the second one. The production environment only
knows the record types and fields that were deployed to it, and released versions can't sync
without them. Deployed fields can't be removed again.

Before the first release, and after changing a model in `Store.swift`:

1. Run the app from Xcode with the launch argument `-prepareICloud YES`, on a device that is
   signed in to iCloud. It creates all record types and fields in the development
   environment, including those no record has used yet.
2. Open the container in the [CloudKit Console](https://icloud.developer.apple.com) and
   choose **Deploy Schema Changes**.

Then raise `CURRENT_PROJECT_VERSION`, choose **Product > Archive** in Xcode and upload the
archive to App Store Connect.

The two kinds of versions keep separate databases on the phone, because each remembers what
it has uploaded. The first released version copies the data of a development version it
replaces. After that, running the app from Xcode on the same phone shows the old data again.

The App Store links to the privacy policy in [PRIVACY.md](PRIVACY.md), and so does the app.
Update it when the app starts to handle data in another way.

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
