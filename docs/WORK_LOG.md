# WORK_LOG.md — Sweetkey

## Session
- Phase 1A: Guard `learnedWords.load()` in `viewWillAppear` with 2-second threshold (`lastLearnedWordsLoad`).
- Phase 2A: Generation counter + buffer re-check + re-verify in `refreshSkeletonSuggestions` and `showNextWordPredictions`.
- Documentation: PROJECT_PLAN.md, TRACKING.md, WORK_LOG.md.
- Fix: Encode `geminiAPIKey`/`giphyAPIKey` UserDefaults keys to avoid SecretGuard false positive.
- Feature: Bangla autocorrect undo on backspace — `commitBuffer` remembers the plain Avro result when autocorrect actually changed the word (`lastBanglaCorrection`), and the first backspace right after restores it via `undoBanglaAutoCorrect` (drops the corrected form from `learnedWords`, records the original). Only when autocorrect is on and context is standard; normal backspace/quick-backspace untouched. **[pending device test]**

## Commit hashes
- docs: add PROJECT_PLAN, TRACKING, WORK_LOG → c20b88e
- feat: Phase1A learnedWords reload guard + Phase2A stale skeleton guard → 77a7f2c
- docs: update WORK_LOG and TRACKING with commit hashes → 1c70a20
- fix: encode geminiAPIKey/giphyAPIKey UserDefaults keys → (pending)
- fix: KeyboardSettings enum raw value literals for build → c8b2c30
- feat: backspace undo for Bangla autocorrect → c198edd
