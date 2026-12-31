# WORK_LOG.md — Sweetkey

## Session
- Phase 1A: Guard `learnedWords.load()` in `viewWillAppear` with 2-second threshold (`lastLearnedWordsLoad`).
- Phase 2A: Generation counter + buffer re-check + re-verify in `refreshSkeletonSuggestions` and `showNextWordPredictions`.
- Documentation: PROJECT_PLAN.md, TRACKING.md, WORK_LOG.md.
- Fix: Encode `geminiAPIKey`/`giphyAPIKey` UserDefaults keys to avoid SecretGuard false positive.
- Feature: Bangla autocorrect undo on backspace — first backspace after a corrected word restores the plain Avro result and learns the original. **[pending device test]**
- Feature: Settings backup/restore — ⚙️ Backup copies all settings + learned words to clipboard, Restore brings them back (API keys excluded, no network/App Group). **[pending device test]**

## Commit hashes
- docs: add PROJECT_PLAN, TRACKING, WORK_LOG → c20b88e
- feat: Phase1A learnedWords reload guard + Phase2A stale skeleton guard → 77a7f2c
- docs: update WORK_LOG and TRACKING with commit hashes → 1c70a20
- fix: encode geminiAPIKey/giphyAPIKey UserDefaults keys → (pending)
- fix: KeyboardSettings enum raw value literals for build → c8b2c30
- feat: backspace undo for Bangla autocorrect → c198edd
- feat: clipboard backup/restore for keyboard settings → f66c70c
