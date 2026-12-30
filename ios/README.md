# syss.la for iPhone

Tracks billable hours per customer and project: a start/stop timer, entries you
can edit, and a monthly report. The data is stored on the iPhone, in a SwiftData
database. Rates and amounts are hidden until you unlock them with Face ID, Touch ID
or your passcode.

- `Syssla/`: the SwiftUI app
- `SysslaCore/`: data, storage, import and reports, as a Swift package without any UI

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

## Bring your hours from the old app

This app has the same bundle identifier as the Expo app, so it replaces it on your
iPhone. It can't read the old app's own storage, only what that app stored on GitHub.

1. Sync the old app, and check that your archived customers are in
   `customers/customers.json`: the Expo app leaves them out when it uploads.
2. Create a [fine-grained token](https://github.com/settings/personal-access-tokens/new)
   for only that repository, with read access to **Contents**.
3. In the new app, enter both under **Settings** and choose **Import**.

The import only reads from GitHub, and the app doesn't keep the token. Importing
again adds what is missing and never changes what is already there. It also brings
back entries you deleted after the first import.
