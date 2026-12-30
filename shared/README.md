# Shared data format

The files that the Expo app stored in a GitHub repository, and the report they must
produce. The iPhone app stores its data on the device and only reads these files, to
import your old hours. Every syss.la app is tested against the examples in this folder.

```
customers/customers.json        all customers
projects/projects.json          all projects
timeentries/2025-11-09.json     time entries that started on that UTC date
```

The Expo app stored projects but had no screen for them, so `projects/projects.json`
is often missing. Its todo sync also wrote a second copy of the time data to `time/`.
The import ignores that copy.

[`storage.schema.json`](storage.schema.json) defines the fields.

## Rules for importing

- **Ids** are strings and never change. Old ids are millisecond timestamps, new
  ones are UUIDs.
- **Timestamps** are ISO 8601. Accept any offset, with or without fractions.
- **Missing values** are left out or `null`.
- **Duplicates:** the Expo app could leave an old copy of an entry behind when
  its date changed. If one id is in several files, keep the copy with the latest
  `start` and tell the user.
- **Broken files:** if a file cannot be read, stop, say which one, and import nothing.
- **Existing records:** never replace a record that is already on the device.

## Billable time

- `durationMinutes` is the billable time. If it is missing, use `end - start`
  rounded to the nearest minute. An entry with neither counts as 0.
- An entry belongs to the month in which it **started**, in the user's own time
  zone. The file name uses UTC, so the two can differ around midnight.
- Amount per customer and month = total minutes / 60 × `rate`, rounded to two
  decimals, excluding VAT. Without a `rate` there is no amount. A missing
  `currency` means `SEK`.

[`expected/report-2025-11.json`](expected/report-2025-11.json) is the report that
the example files must produce.
