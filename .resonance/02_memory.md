# Memory Log

## 2026-12-22 – FTP isolation

- Use only the literal existing legacy FTP base `/arcana/`. Never inspect parents or sibling directories, infer the base, mirror, or delete. Keep the upload script separate from the artifact revision and verify the working directory after each change. Production mapping and credentials remain operator-owned. MLSD can show a symlink as a directory or file. Check Unix LIST -a inside the verified base first and reject links before following any child.

## 2026-12-22 – Cross-origin recovery

- Size-check the exact merged UTF-8 archive before inserting a checkpoint or writing preferences. Two valid files below 1 MiB can exceed the export limit together. Check after score deduplication and ranking so a duplicate remains safe to retry.

- Export reads IndexedDB before legacy fallback; a stored empty string is intentional, while an explicitly invalid row is corruption. Use `getKey` to distinguish a missing row from a stored null. Insert only when no destination checkpoint or legacy save exists, in one read-write transaction.
- The shared studio origin owns other applications too. Arcana owns `flutter.arcana_language_code` there; the old origin and native app retain `language_code`. Use one preference-key definition for normal gameplay and transfer; serialize recovery and preference writes with Web Locks in supported browsers.
- Legacy Flutter offline workers can cache the old application code. Keep a direct recovery path, unregister only the Arcana root worker, and retain caches and player data. A local previous-release fixture verifies the real transition.

## 2026-01-09 - Resonance Initialized
- Framework setup complete
- 16 specialist roles downloaded

## 2026-01-09 - Quality Assurance Audit Completed
- Identified critical lack of validation for insufficient cards in `GameService.startRound()`.
- Discovered null-safety risk with `trumpColor` when an Arcanum is the trump card.
- Noted fragility of the "dummy card" magic string pattern in `AiService`.
- Confirmed Flutter project has 100% test pass rate for existing unit tests.
- Lessons: Use explicit state machine guards when waiting for user input (like trump color selection) to prevent logic races.
- Lesson: Magic numbers in AI heuristics should be extracted to constants for maintainability.
- Reference: Detailed report at `docs/reports/QA-2026-01-09.md`.

## 2026-01-09 - Critical QA Fixes Implemented
- Fixed QA-01: Added deck size validation to `GameService.startRound()`.
- Fixed QA-02: Added state guards in `isValidMove` and `playCard` for null trump color.
- Fixed QA-03: Refactored `AiService` to use `Card.dummy()` and `isDummy` getter instead of magic strings.
- Implementation confirmed with Ralph Loop reproduction scripts.

## 2026-01-09 - PR 9 Merged (Accessibility & Animations)
- Feature: Added `Semantics` to `CardWidget` and game controls for better screen reader support.
- Feature: Added interactive animations to cards using `flutter_animate`.
- Fix: Successfully resolved conflicts between PR changes and local stashed work (lint fixes).
- Lesson: `flutter_animate` entry animations in tests require `await tester.pumpAndSettle()` to avoid "Timer still pending" errors.
- Lesson: Adding new services like `LocalizationService` to core widgets requires updating all associated widget tests to provide the service via `ChangeNotifierProvider`.

## 2026-01-09 - Performance Optimization & Test Expansion
- Implemented memoization in `AiService` for `_cardStrength` and `_calculateWinProbability`.
- Result: Reduced redundant iterations during bidding and decision making.
- Added 8 new tests:
  - `test/ai_strategy_test.dart`: Strategy validation for bots.
  - `test/card_widget_test.dart`: UI rendering validation for `CardWidget`.
- Total test suite now stands at 13 tests, all passing.
- Lesson: Widget tests involving animations require `pumpAndSettle()` to handle pending timers.
- Lesson: Provider dependencies in widgets must be explicitly mocked/provided in `testWidgets`.

## 2026-12-22 - Web renderer and font security
- `--no-web-resources-cdn` keeps Flutter CanvasKit executable assets local, but Flutter independently fetches default Roboto and fallback fonts. Bundle the ordinary text/symbol fonts with licenses and prove no external requests in real browser standard gameplay. Retain the engine fallback for user-supplied Unicode beyond the bundled glyphs; document it. Verify scoped app headers through real Apache and protect FTP synchronization files and directory indexes.
