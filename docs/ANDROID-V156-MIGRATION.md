# Battle Bear — iOS migration baseline (2026-12-05)

Battle Bear is a battle-report analysis and planning application, not a game. Mini-games in Tuna's Wonders are optional features of the application.

## Authoritative Android reference (read-only)

- WOS-Live-Analyzer-v0.9.21.156-Native-Intelligence(1).zip
- versionName 0.9.21.156; versionCode 201
- SHA-256: 94611235249e1906325548e7c8ef3d144a876d5c908d165614391d564510cfa4
- Android source, repository, signing and build pipelines must not be modified by this migration.

## Recovered iOS baseline

BattleBear-iOS-v0.2.0-Android-v0.9.21.81.zip (12 October 2026), iOS version 0.2.0 build 2. The source includes SwiftUI, ReplayKit broadcast extension, Vision OCR, app-group storage, report history, Ratio Lab, Hero Library, planners and offline Tuna room. The original iOS workflows and supporting scripts are restored on this branch, but the complete source/assets are not yet imported into GitHub. Do not attempt the workflows until source import. Thirteen existing offline mini-game regression tests were re-run successfully on 5 December. The 19 supplied XCTest cases, Xcode build and iPhone tests remain unexecuted.

## Migration gates, in order

1. Import the recovered iOS project in full, including approved artwork and resources, to BattleBear-iOS only; make the unsigned Xcode build and tests pass.
2. Bring the report schema, validation and scanner in line with current Android policy: troop counts and stats, no hero/tier OCR. Remove legacy hero/expert completion requirements when updating the Swift scanner. Preserve validated reports and migration compatibility.
3. Port v156 native FormationAdvisor, objectives, learning and history behavior. Implement AcademyScannerShadow as experimental logging only; six deterministic hypothetical enemy profiles, mean primary objective, secondary tie-break, 2 percentage-point rounding preference. Keep production recommendations distinct from the preview and verify the 64 attack / 38 defense candidates and 40 parity cases plus invalid-input tests. Do not claim live combat accuracy.
4. Port the current offline Academy assets and their native bridges, then update Attack, Defense, Brawler, Science, History and Maniac rooms and the current Training Arena. Keep SvS and Foundry outside the shared AI workflow, per existing requirements. Preserve approved art/style.
5. Update Tuna's Sanctuary/Wonders, assets and optional Queen Tuna chat. Do not claim a native AI runtime is ready: v156's Android llama.cpp bridge is experimental, not activated, and lacks verified native build/inference/model checksum. Implement an iOS-specific offline runtime only after verification.
6. Test report scanning, all rooms, ratio constraints, history persistence, app/extension lifecycle, and actual iPhone layout/memory. The Android reference itself has no full Android build/device verification in its v156 release notes.
7. Configure user-specific Apple Developer signing and App Store Connect, run signed IPA workflow, then upload to TestFlight only when intended.

## Key platform difference

Use ReplayKit/Vision rather than Android MediaProjection/ML Kit. Android-style cross-app floating overlays cannot simply be copied to iOS. Keep recording app/extension permissions, storage and app signing separate from Android. Apple account credentials are not part of source control.

The repository is public; never commit signing credentials, provisioning files, private keys, personal reports or user data.
