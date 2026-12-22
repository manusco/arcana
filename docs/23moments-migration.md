# Arcana migration to 23moments

## Approved destination and release contract

The new Arcana frontend will be at `https://23moments.com/play/arcana/`. The studio owns `/arcana/`, its information page. Arcana owns its release directory only. Keep the current subdomain available until saved state transfer and the new game pass acceptance checks. Do not change production destinations or execute live transfers from this preparation.

## Local preparation

Run `flutter pub get`, `flutter analyze`, `flutter test`, then use `python3 scripts/build_web.py studio` to build a standalone web release in `build/web-studio`. For a legacy-root release, use `python3 scripts/build_web.py legacy` to build `build/web-legacy`. The explicit targets set Flutter's base, Open Graph URLs, PWA scope, app identity and start URL. Flutter's generated offline service worker is disabled for these release builds to avoid stale caches. Existing registrations on legacy devices need explicit testing and retirement before redirect. Cache headers must be verified with the studio's parent rules; the app supplies its own `.htaccess`.

Run `python3 -m unittest discover -s scripts -p 'test_*.py'`. The studio repository provides `node scripts/test-arcana-web.cjs` from its root (with both Arcana builds, studio build, and the sibling Arcade Playwright installation available) for the composed URL smoke test. Serve the studio artifact under the real path locally and test loading assets, game start, legal navigation if present, reload, checkpoint restoration, language, and scores. Test mobile and desktop on Chromium and WebKit. Record the artifact revision and build output. Never send the studio target artifact to the current legacy destination. The nested target needs its own separately authorized publishing contract. Its public URL does not determine an FTP path.

## Recovery link and offline rehearsal

Default legacy builds keep file export and import available without advertising the future address. Studio always links back to legacy recovery. Only after the operator verifies the hosted nested app, reload, recovery and data round trip should a legacy release be built with `python3 scripts/build_web.py legacy --studio-accepted`. Rebuild without the flag to hide that link again.

With an explicitly supplied operator candidate base, run `python3 -I scripts/transfer_web.py build/web-studio --studio-plan --base "$ARCANA_CANDIDATE_BASE"` locally. Supply an absolute non-root directory with a trailing slash separate from the legacy tree. The check validates local filenames, both HTML bases and PWA scope, identity and start URL. It cannot verify the hosting mapping and never connects. It cannot be combined with `--upload`. The operator must independently verify confinement and the mapping to the public game path before a future transfer change can replace the active base.

## Manual legacy transfer

Only the operator may dispatch the legacy workflow. It still takes a full `artifact_commit` SHA containing the prebuilt `web-release/` directory. The transfer script comes from the workflow revision in a separate checkout. Check the planned files locally with `python3 -I scripts/transfer_web.py build/web-legacy --base /arcana/`. This command runs offline.

Never read, list, enter, write, rename or delete outside the explicitly configured FTP base. The legacy base must already exist at exactly `/arcana/`. No discovery, parent probes, base creation, mirroring or deletion are allowed. The uploader requires verified explicit FTPS for both control and data, verifies the working directory after each absolute directory change and creates only missing child directories. It refuses links, special files, unexpected path characters and nested-target builds. Inside verified directories only, it compares Unix `LIST -a` with `MLSD` and rejects visible links, unsupported formats, mismatches and unexpected file types before creating any directories. It checks every parent from the base before uploading and renaming each temporary file. Both builds deny HTTP access to `.arcana-upload-*` files. For the first transfer, the operator must verify this denial is already effective before staging files, including the new `.htaccess`. The root index is published last.

The operator must verify credential isolation, actual physical mapping, absence of escaping server aliases or symlinks, and support for rename over an existing file before release. FTP working directory checks cannot prove physical isolation. A failed transfer stops immediately and may leave previously replaced files or an incomplete temporary file inside the base. The operator can retry the same verified artifact or restore the previous verified legacy artifact using the same workflow. Old assets remain in place.

## Browser data transfer

The web lobby's **Player data** action opens a dedicated recovery screen. The new and old builds expose `/play/arcana/recovery/` and `/recovery/` respectively. Use Export on the original address, save the local `arcana-player-data.json` file, then use Import on the studio address. The links on the recovery screen allow direct navigation between the two addresses. The player should close other Arcana tabs while transferring. Entering the recovery screen uses a fresh page so no active game controller keeps writing a checkpoint from that page.

| Owner | Storage | Key |
| --- | --- | --- |
| `MatchStorage` | IndexedDB `arcana-match`, `checkpoints` store | `arcana_match_v1` |
| Legacy match fallback | Local storage | `flutter.arcana_match_v1` |
| Localization service | SharedPreferences web local storage | old `flutter.language_code`, studio `flutter.arcana_language_code` |
| High score service | SharedPreferences web local storage | `flutter.arcana_high_scores_prod` (dev/staging variants are environment-specific) |

The version 1 JSON archive contains `format: arcana-player-data`, `version`, `match`, `language`, and `scores` only (maximum 1 MiB). `match` is null for absence, an empty string for an intentional clear, or the validated serialized checkpoint. Export reads the current checkpoint without changing the source; a committed empty record suppresses a legacy fallback. The destination accepts a match only when neither a committed checkpoint nor a legacy saved match exists, using a single IndexedDB transaction. An existing match/tombstone or language choice wins. Scores merge by exact player name, keep the higher score, and retain the best 100 with deterministic ties. Web Locks coordinate recovery and ordinary Arcana preference writes on supported browsers. Browser storage failures are reported; any completed change is safe to retry, and no source records are erased. No data leaves the player's device or is encoded in the URL.

The recovery screen uses the existing `ArcanaTheme` controls, gold primary button, responsive single column and English/German copy. It surfaces imported, preserved, absent and failed states in a live region. Desktop/mobile screenshots and browser smoke evidence were reviewed. Returning to the game reloads the app so preferences and the match are read from the destination origin. The old and new storage keys are intentionally distinct where the old generic language key would collide with other Flutter games.

## Legacy offline clients and redirect compatibility

The legacy release includes a retirement `flutter_service_worker.js` with no fetch handler. Its update unregisters the previous offline worker without clearing browser storage or caches, and the legacy recovery page's scoped entry script unregisters only Arcana's root worker before loading the new game bundle. It reloads once if the old worker still controls the page and offers an explicit retry if another tab keeps it alive. The nested release supplies no retirement worker for the studio root. The old domain must continue serving `/recovery/`, its `entry.js`, and the root Flutter bootstrap, main JavaScript, assets, CanvasKit, manifest and artwork that the recovery page references. Never redirect those asset paths to the studio host. Keep legacy HTTPS available for players who return later.

## Release and rollback gates (operator-owned)

1. Verify actual scoped FTPS destination, permissions, strict TLS, and the previous artifact. The new `build/web-studio` artifact owns `/play/arcana/`; the studio root and `/arcana/` information route stay studio-owned. Use `build/web-legacy` for the old host while the root still plays.
2. Publish and locally/operationally verify the new release and legacy recovery update before linking players to the studio recovery page. Verify effective cache headers, old offline client recovery, browser data migration using synthetic data, and gameplay on both hosts.
3. Switch studio links only after the new target and recovery are confirmed. Temporary root redirect first, preserving query and fragment, with explicit exceptions for recovery and its required legacy assets. Test the old bookmark and the direct recovery path before permanent redirect approval.
4. If needed, revert studio links and old root redirect to the last verified version, preserve both origins and the recovery route, and keep both sets of player data. The user file is a portable recovery option. No production operation was executed during implementation.

## Reproduction

- `flutter analyze --no-fatal-infos` and `flutter test` using Flutter 3.38.3/Dart 3.10.1 (`19074d12`).
- `python3 scripts/build_web.py legacy` and `python3 scripts/build_web.py studio`; `python3 -m unittest discover -s scripts -p 'test_*.py'`.
- From the studio repo with the sibling Arcade Playwright installation and studio `npm run build`, run `node scripts/test-arcana-web.cjs` and `node scripts/test-arcana-migration.cjs`. Use the platform approval flow for browser launches. Tests run only on loopback or virtual HTTPS origins fulfilled by loopback fixtures.
- For the pre-migration worker case, build Arcana commit `714a249` in a temporary checkout with `flutter build web --release --base-href / --pwa-strategy=offline-first --output build/web-offline`. Set `ARCANA_LEGACY_OFFLINE_BUILD` to that absolute artifact directory when running the migration script. This installs the original worker in an isolated browser context and switches the fixture to the new legacy artifact before navigating recovery.

Production publishing and redirect configuration are still operator gates. User data is never transferred in testing; these checks use synthetic local records.

## Local verification, 2026-12-22

- Flutter 3.38.3 with exact project revision `19074d12`; analyzer has 21 pre-existing informational findings, no errors or warnings; 48 Flutter tests and three release contract tests pass. Both builds generated successfully.
- The composed desktop Chromium and mobile WebKit suites passed actual file export/import, named match resume, source and destination storage isolation, language and score merge, duplicate and concurrent imports, existing match and language conflicts, 100-record cap, legacy fallback and tombstones, corrupt/oversize input, cancelled picker, unavailable IndexedDB and localStorage errors, partial writes and retry. A virtual HTTPS fixture verified production score-key isolation, and the offline-first build of `714a249` successfully recovered after retiring its previous service worker without deleting data or caches.
- Actual compiled studio and both Arcana artifacts served through a loopback Apache fixture returned correct routes, cache headers and JavaScript MIME. Existing studio deployment and application tests passed. An isolated studio `arcana-preview` build also verified real homepage and information-page play links into the nested app on both browsers; the standard studio build retains the original links. The studio source `src/config/arcana.ts` owns the eventual coordinated link switch.
- Local implementation is verified. Public FTPS transfer, hosted destination and old redirect are intentionally pending operator authorization and proof. No public hosting, real accounts or real player data were accessed.

## Security hardening, 2026-12-22

The original 52 hosted Pub lockfile entries were checked against OSV's querybatch endpoint with ecosystem `Pub`, returning zero advisories. Google Fonts' unused runtime dependency was removed, reducing eight locked dependencies. A second OSV scan of all 44 remaining hosted package versions also returned zero advisories. The release builder uses `--no-web-resources-cdn` to load executable Flutter CanvasKit assets from the game origin. Normal game typography is bundled with its OFL license. Roboto (`google/fonts` `ofl/roboto/Roboto[wdth,wght].ttf`, SHA-256 `d7598e12c5dbef095ff8272cfc55da0250bd07fbdecbac8a530b9b277872a134`) and Noto Sans Symbols (`google/fonts` `ofl/notosanssymbols/NotoSansSymbols[wght].ttf`, SHA-256 `f7e7e04b4a24b6c78893d50cbfd2b2f6cae49617ab047bfef668d252adb128f7`) were sourced from the upstream public Google Fonts repository. Flutter's font fallback can still request additional Unicode font files for unsupported user-supplied glyphs.

The release-supplied Apache rules disable directory listings, deny access to FTPS synchronization state, enable MIME-sniffing protection, limit cross-origin referrer disclosure, deny embedding and object content, and constrain the document base to this origin. They do not change another application's headers or service-worker registrations. Actual production enforcement remains an owner release gate. The approved shared-origin boundary remains: independently trusted game code is required because a URL path is insufficient to isolate browser storage from same-origin code.

Verification: 48 Flutter tests, 21 pre-existing analyzer informational findings with no errors or warnings, four release contract tests including rejection of remote CanvasKit, both builds, actual local Apache header tests and denial tests, and Chromium and WebKit launch/play/reload on both legacy and nested targets with zero external requests on that standard path all passed.
The final Chromium and WebKit migration matrix also passed named match return, compact mobile table options, merge/conflict, malformed/oversize input, duplicate and concurrent imports, tombstones, failed storage/retry, production-key origin isolation and previous offline worker retirement. The browser test now selects the compact table menu on narrow viewports rather than expecting the desktop toolbar action.
