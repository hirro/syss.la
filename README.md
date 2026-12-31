# syss.la

Track billable hours per customer and project: a start/stop timer, a calendar, and what
to invoice each month. Rates and amounts stay hidden until you unlock them.

There are two native apps, with the same design and separate data:

- [`ios/`](ios/README.md): the iPhone app, in SwiftUI. Data is stored on the iPhone and
  syncs through your private iCloud.
- [`android/`](android/README.md): the Android app, in Kotlin and Jetpack Compose. Data is
  stored only on the phone.

Each folder's README explains how to build, test and release the app.

"Syssla" is Swedish for something to do.

## The old Expo app

syss.la used to be an Expo app with todos, a wiki and time tracking, stored in a GitHub
repository. Its last version is
[commit `672c71e`](https://github.com/hirro/syss.la/tree/672c71e455a51ec49e9b915c352f433e7d6015d2).

## License

syss.la is dual-licensed under the [AGPL-3.0](LICENSE.md) for open use and a
[commercial license](COMMERCIAL_LICENSE.md) for closed-source or embedded applications.

```
SPDX-License-Identifier: AGPL-3.0-or-later OR LicenseRef-syss.la-Commercial
```

© 2025 [Jim Arnell](https://github.com/hirro)

For commercial inquiries: **contact@syss.la**
