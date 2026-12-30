# Shared data format

Your hours live as JSON files in a GitHub repository of your own. Every syss.la
app reads and writes the files described here, and is tested against the example
files in this folder.

```
customers/customers.json        all customers
projects/projects.json          all projects
timeentries/2025-11-09.json     time entries that started on that UTC date
```

This is the layout the Expo app reads and writes for customers and time entries,
so existing data keeps working. `projects/projects.json` is new: the Expo app
stored projects but had no screen for them. The Expo app's todo sync also wrote a
second copy of the time data to `time/`. It never read that copy back, and the
new apps ignore it.

[`storage.schema.json`](storage.schema.json) defines the fields.

## Rules

- **Ids** are strings and never change. Old ids are millisecond timestamps, new
  ones are UUIDs.
- **Timestamps** are ISO 8601. Write them in UTC with milliseconds
  (`2025-11-09T20:00:00.000Z`). Accept any offset, with or without fractions.
- **Missing values:** leave the field out. Read `null` as missing, because the
  Expo app writes `null`.
- **An entry's file** is the UTC date of its `start`. When `start` moves to
  another date, the entry moves to that file. Delete a file that has no entries
  left.
- **Duplicates:** the Expo app could leave an old copy of an entry behind when
  its date changed. If one id is in several files, keep the copy with the latest
  `start` and tell the user.
- **Customers and projects** are archived, never deleted, so that old entries
  keep their names.
- **A running timer** is not stored here. It stays on the device until stopped.
- **Broken files:** if a file cannot be read, stop and say which one. Never
  overwrite it.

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

## Syncing

Each app remembers the records as they were at the last sync and compares three
versions of every record: last sync, device, and GitHub.

- Changed in one place: that change wins.
- Changed in both: the device wins.
- Edited in one place and deleted in the other: the edit wins.

All changed files go into one commit. If someone else pushed in the meantime,
fetch and merge again. Never force-push.
