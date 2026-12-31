# PROJECT_PLAN.md — Sweetkey

## Goal
Improve reliability of the Sweetkey Bangla iOS keyboard extension:
- Guard learned-words reload on every `viewWillAppear`.
- Cancel stale skeleton/next-word suggestion results when buffer state changes.
- Keep memory-safe behavior (extension limits).

## Tasks
- **Task A (Phase 1A):** Guard `learnedWords.load()` in `viewWillAppear` with a 2-second threshold (`lastLearnedWordsLoad`).
- **Task B (Phase 2A):** Generation counter + buffer re-check + re-verify in `refreshSkeletonSuggestions` and `showNextWordPredictions`.
- **Task C (optional):** Documentation + tracking.

## Out of scope
- No changes to .github/workflows, signing, entitlements, Info.plist, NSExtension, bundle id, project.pbxproj, dependencies.
- No builds / xcodebuild / terminal / device runs unless explicitly asked.
