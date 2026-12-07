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

## Repository layout

The Flutter application will live at the repository root. Song source files and import tooling will be kept separate from the app code so that extracted lyrics can be reviewed before being loaded into the database.

## Song content workflow

1. Extract text from the supplied songbook scans/PDFs.
2. Preserve Hindi/Devanagari lyrics, stanza order, and song numbers.
3. Review uncertain OCR output against the original pages.
4. Import reviewed records into SQLite.
5. Verify index entries and song navigation.

No song lyrics are considered verified until they have been checked against the source pages.

## Development status

- [x] GitHub repository connected with write access.
- [ ] Flutter project scaffold.
- [ ] SQLite schema and repository layer.
- [ ] Song index, sorting, search, and detail screen.
- [ ] Import and validate source song content.
- [ ] Voice search.
- [ ] Android/iOS build and device testing.
