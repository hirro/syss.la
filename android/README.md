# syss.la for Android

Native app in Kotlin and Jetpack Compose. It tracks hours per customer and project and shows what to invoice each month. It follows the same design as the iPhone app but is a separate app with its own data, stored only on the phone.

## Build and test

You need JDK 21 and the Android SDK. Android Studio has both.

```sh
cd android
./gradlew testDebugUnitTest lintDebug   # tests, and pictures in app/build/outputs/roborazzi
./gradlew installDebug                  # on a connected phone
```

## Code

| File | Contains |
| --- | --- |
| `Model.kt` | Customers, projects, entries, the timer and the monthly report. No Android code. |
| `Store.kt` | Saves everything in one JSON file. A file that can't be read is never replaced. |
| `AppModel.kt` | What the screens show and do. |
| `Formatting.kt` | Hours, money, sharing and export. |
| `ui/` | The screens. |

Amounts are hidden until unlocked with fingerprint, face or screen lock, and again when you leave the screen or the app.

## Release

1. Raise `versionCode` in `app/build.gradle.kts`. Google Play never accepts the same one twice.
2. Create `android/keystore.properties` with `storeFile`, `storePassword`, `keyAlias` and `keyPassword` for the upload key. Git ignores this file and `*.keystore`. **This repository is public, so never commit them.**
3. Run `./gradlew bundleRelease` and upload `app/build/outputs/bundle/release/app-release.aab` in Play Console.

The privacy policy that Google Play links to is [PRIVACY.md](PRIVACY.md). Update it when the app starts to handle data in another way.
