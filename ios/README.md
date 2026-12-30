# syss.la for iPhone

Tracks billable hours per customer and project: a start/stop timer, entries you
can edit, and a monthly report. The data is stored in a GitHub repository of your
own, in the format described in [`shared/`](../shared/README.md).

- `Syssla/`: the SwiftUI app
- `SysslaCore/`: data, sync and reports, as a Swift package without any UI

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

The tests also run on Linux.

## Connect your data

1. Create a private GitHub repository, or use the one from the Expo app.
2. Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new)
   for only that repository, with read and write access to **Contents**.
3. Enter both under **Settings** in the app.

This app has the same bundle identifier as the Expo app, so it replaces it on your
iPhone. It reads your hours from GitHub, not from the old app. Sync the old app
first, and check that your archived customers are in `customers/customers.json`:
the Expo app leaves them out when it uploads.
