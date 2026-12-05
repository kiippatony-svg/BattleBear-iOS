# Battle Bear iOS Core v6

Native Swift package, iOS 16+, derived from the user's Android 0.9.21.156 ZIP
and BattleBear-iOS-core-v5.zip. No Android source changes and no changes to
v5 production Swift source.

## Build and test

Open Package.swift in Xcode or run `swift test` at this package's root
on a machine with Swift 5.9 or later. The workflow in .github/workflows
runs the same tests on macOS, without device signing. A full app build is
not part of this Core package.

## Integrate

Create one BearCore per app-owned archive file (for example Application
Support/BearIntelligence/bear-memory.json). Await it from a SwiftUI task.
Convert finalized capture fields to BearObservation, or use
BearObservation.importAndroidJSON with the Android report JSON array.
The source's six stored formation percentages (ip/lp/mp, eip/elp/emp) are
used as stored, not inferred from incomplete OCR. Set status VALIDATED
only when the upstream report has been validated.

```swift
let core = try BearCore(archiveURL: archiveURL)
let integration = BearIntegration(core: core)
try await integration.start(history: validatedHistory)
let intake = try await integration.capture([newObservation])
let text = try await integration.diagnostics(history: validatedHistory + [newObservation])
```

BearVision is the independent numeric gate, not the Apple Vision OCR
engine. BearTacticalAI and AcademyScannerShadow must remain shadow-only.
Do not use their scores as probabilities or overwrite production advice.
OpponentIntelligence accepts chronological validated battles.

See PORT-STATUS.txt and TEST-RESULTS.txt for scope and verification.
