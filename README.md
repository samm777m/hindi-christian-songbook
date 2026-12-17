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


## Release and song catalogue policy

- Each APK contains the app and the complete approved text catalogue in `assets/data/songs.json`.
- On first database access after install/update, approved bundled songs are synchronized into the existing SQLite database in one transaction.
- New song numbers are inserted; changed records are updated in place by song number; unchanged records are left untouched. Existing songs not present in the APK are not deleted.
- The SQLite database is not deleted or recreated for song catalogue updates. Schema changes require a versioned migration.
- Original scanned images and PDF source documents are retained outside the Flutter app assets and are never bundled in the APK. Only the launcher icon and approved song text are app assets.
- Unreviewed draft text is kept in the repository for editorial review, not bundled into the app.
- GitHub's approved `songs.json` catalogue is the authoritative source; manually edited local song text for a song number is replaced by the approved bundled version at the next APK update.

## Android update signing

For Android to accept an APK update over an existing installation, every distributed APK must use the same application ID and signing certificate, and its version code must increase. CI debug builds currently use ephemeral runner signing and are not suitable as a guaranteed upgrade path. A persistent release keystore must be configured through GitHub Actions secrets before distributing upgrade-compatible APKs.


## Two-song review APK

The current preview catalogue contains only Songs 1 and 2, transcribed from the original printed PDF pages. It retains the scripture reference, tune reference, page heading, chorus text, stanza numbering, and Song 2 right-column annotations. The review build is intended for on-device layout and content approval before any additional songs are imported.

Build validation refresh after reader cleanup and syntax correction.
