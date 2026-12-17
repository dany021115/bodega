# Spec · download-space

## Why

A download that does not fit fails halfway, after minutes on a slow link, with a message about a write error. The server tells the size before it sends a byte.

## What

- **DS1** Before writing, the app compares the bytes still to come with the free space of the disk that holds `downloads/`. If they plus a reserve of 200 MB do not fit, nothing is written and an error says how many MB it needs and how many the disk has.
- **DS2** Resumed downloads count only what is missing. A server that gives no length, and a disk that does not report its free space, are not blocked: the check only refuses what it knows will not fit.
- **DS3** Sizes are in MB of 10^6 bytes, and in GB (one decimal) from a thousand MB on, as every other size of the app (F-15).

## Out of scope

The CLI, which downloads with `curl`; the space an installer, an extraction or a bottle takes afterwards, which no server announces.

## Verification

`downloader_test` serves a real file from a local server and fakes the free space: too little is refused with the `.part` not created, exactly enough downloads, an unknown space downloads. A test reads the real free space of a folder with `df`.
