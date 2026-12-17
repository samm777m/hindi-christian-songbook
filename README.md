# Hindi Christian Songbook

A mobile songbook for Hindi Christian worship songs.

## Product goals

- Android-first application with a path to iOS support.
- Store song metadata and Hindi lyrics locally in SQLite.
- Show one song per reading screen.
- Browse an index with serial number, song number, and song title.
- Open a song directly from the index.
- Search by song number, title, and lyrics.
- Sort the index by song number or title/lyrics.
- Navigate between songs by song number.
- Add microphone-based voice search.
- Keep the interface readable, accessible, and friendly.

## Proposed technology

- Flutter (single codebase for Android and iOS)
- SQLite via `sqflite`
- Local preferences via `shared_preferences`
- Voice input via `speech_to_text`

The minimum Android version will be confirmed against the build environment and selected Flutter/plugin versions before release. The initial target is Android 5.0 (API 21) or newer, subject to dependency compatibility.

## Song content workflow

1. Receive a song PDF, scan, or lyrics text from the user.
2. Transcribe every printed element, including right-column text and numbers.
3. Preserve song numbering, page sequence, stanza order, and original layout.
4. Show the complete transcription to the user for checking.
5. Import a song into SQLite only after explicit user approval.

Unverified OCR and draft transcriptions must never be imported into the approved catalogue.

## Catalogue reset

- The approved bundled catalogue is intentionally empty on branch `reset-empty-song-catalogue`.
- SQLite schema and application features are retained.
- Database version 6 clears existing song rows once when an installed version 5 database is upgraded. It does not delete the database file or schema.
- Later songs are added only after the user has checked and approved their complete transcription.
- Right-column entries are part of song content and must be stored with enough positional information to reproduce their placement in the song reader.

## Release and signing

- Original scanned images and PDF source documents are retained outside Flutter app assets.
- GitHub's approved song catalogue is the source for bundled song content.
- Android updates must use the same application ID and signing certificate, with an increased version code. A persistent release keystore must be configured in GitHub Actions before distributing upgrade-compatible APKs.
