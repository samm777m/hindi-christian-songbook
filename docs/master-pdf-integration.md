# Master PDF rendering plan

The approved Song of Zion master PDF is the visual source of truth. The Android reader must not reconstruct its typography, line wrapping, margins, stanza-number alignment, repeat marks, or headings from OCR text.

## Current feature branch

- Adds a one-time PDF import action on the index page.
- Copies the selected PDF into the app's private documents directory.
- Stores the local PDF path in SQLite `app_settings`.
- Adds nullable `songs.pdf_page` mapping, with a non-destructive database version 6 migration.
- When a song has a mapped page and the PDF has been imported, the reader renders that original PDF page with pdfx.
- Text lyrics remain a fallback only when the PDF is not imported or a page mapping is not yet present.
- Existing song records are not deleted by the migration.

## Page mapping

`pdf_page` is the 1-based page number in the 524-page master PDF, not the printed song number. The first and second pages visibly contain printed songs 1 and 2; page 258 visibly contains printed song 258; the last PDF page contains printed song 853. There are 524 song pages and the printed song numbers are non-contiguous later in the book. The complete page-to-song mapping must be generated from the ordered catalogue and checked against the printed page number before all records are enabled.

## Important limitation

The 50.7 MB master PDF is not yet committed as a bundled Android asset in this branch. The current implementation therefore imports the finalized PDF once from device storage. Do not call this a fully bundled APK until the binary source PDF and the complete verified 524-row page/title index are incorporated and the Android build has passed.

## Safety

This branch is based on `stable/approved-build-31`. Do not merge it into the approved branch until the PDF asset, all page mappings, title/search index, and APK have been checked.

## Initial page-number mapping pass (2026-12-20)

An OCR-assisted header pass was run against the rendered source pages. The initial working map is stored at `assets/data/master_pdf_page_map.json`:
- PDF pages 1–12: printed song numbers 1–12.
- PDF page 258: printed song number 258.
- PDF page 524: printed song number 853.

These entries are explicitly marked `HEADER_OCR_MATCH_PENDING_MANUAL_REVIEW`. OCR is a locator aid only, not final verification. Continue processing all 524 pages and manually review ambiguous/mismatched headers before promoting the map into the production SQLite catalogue.
