# Song catalogue review — draft only

This branch is isolated from `main`. Nothing in this folder is wired into the app's production asset catalogue.

## Audit findings

- Master source: `Song_of_Zion_Master_524_Original_Songs.pdf` — 524 scanned pages.
- SQLite source: 524 unique song-number records, numbered 1–853.
- All 524 SQLite titles are blank.
- All 524 SQLite records are marked `OCR_NEEDS_VISUAL_VERIFICATION`.
- `SBook.zip` contains 477 individually numbered song PDFs (plus cover and index PDFs); 47 database song numbers have no corresponding individual PDF in that ZIP.
- The current app imports `assets/data/songs.json`, which currently contains only two records.
- The existing app has a `search_terms` field but does not perform Hindi-to-Latin transliteration matching.

## Review policy

The extracted lyrics are OCR output and are not verified transcription. The generated title candidates are heuristics based on the first plausible lyric line; they must be checked against the original page image. The proposed master-PDF page mapping is only a sorted-order hypothesis and is not safe to use until visually confirmed.

Do not copy this review draft into `assets/data/songs.json`, import it into the production SQLite database, or merge this branch as a finished catalogue.

## Next required work

1. Verify printed song number and page mapping for all 524 master-PDF pages.
2. Compare every title and lyric line with its source image; preserve stanza order and line breaks.
3. Resolve the 47 songs without individual PDFs using the master PDF.
4. Add deterministic Hindi transliteration search terms and tests.
5. Run Flutter analysis, tests and a debug APK build on this isolated branch.
6. Only offer the APK for user review after catalogue completeness and source verification checks pass.
