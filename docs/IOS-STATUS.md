# iOS migration ledger — 0.2.0 build 2

2026-10-12. Source reference: user's Android 0.9.21.81 / versionCode 126.
This is an iOS source update, not a compiled or signed application. Android is read-only.

## Included in this update

- Exact casualty checksum; nonnegative counts matching each side's total; all 24 stats must be finite and nonnegative.
- Restored reports retain identity, mode and session. Contradictory overview/count groups are cleared before rescanning. Validated reports cannot be downgraded by incomplete saves. Partial JSON saves replace fields rather than merging stale numbers.
- Troop-total alternatives participate in checksum solving. Replacing an existing total requires two direct observations and an exact casualty checksum. Missing casualty rows remain unknown rather than fabricated zeros.
- Strict count tokens reject level badges, percentages, progress labels and timestamps. Zero and decimal-comma percentages are accepted. Vision does not mine arbitrary alphanumeric labels for numbers.
- Formation rows can be read after the heading scrolls offscreen only when all three labelled comparison bars provide pixel evidence. Sparse one-/two-type armies require explicit absence evidence, exact totals and two frames before inference of zero.
- Live OCR runs off the coordinator queue. A 20-second timeout retires the request; at most one replacement is permitted per broadcast. A second timeout terminates capture with an error. Late callbacks cannot write a draft or release the next request. Screenshot imports also have a timeout and single-resume protection.
- Pause/resume uses an epoch to discard pre-pause frames. Finish/error invalidates work and resets transient state. A heartbeat distinguishes active capture from stale status.
- In-app result status stays pinned for 3/6/10 seconds (default 6); the next report replaces it immediately. Duplicate notifications are suppressed. iOS controls notification banner duration: the app cannot promise Android overlay behavior.
- Hero Library: supplied 61 Epic/Legendary records, Gen 1–17, portraits, skills, widgets, source URLs and source snapshot dates. Three-hero comparison, saved selection, optional widget stats and explicit percentage-point differences. Role assessments are labelled as app estimates.
- Five skill icon files in the supplied Android archive are zero bytes. Text remains available; these missing icons are omitted. See MISSING-SOURCE-ASSETS.json. No substitute art was invented. Legacy 66-hero formation picker is retained separately.
- Tuna's Wonders: the Vault, the existing 200-question Quiz, Crown Thief, Pearl Shop, permanent collection, four room themes, wardrobe, explicit dance and unlocked Pearl Puzzle. These run offline inside the installed app's WKWebView. There is no hosted website or server dependency.
- Shop prices match Android. The one-time 10,000 test-pearl grant in Android v71–v81 is retained and labelled as a test balance. These are local game points, not money or StoreKit purchases. Collections are iOS-local, not automatically migrated from Android.
- Seated Tuna uses the supplied rig, registered eye-region masks and local fin/tail deformation. Body and throne do not jump during blinking. The supplied standing dance is explicit only. No random dance on a normal tap. Original assets are copied; Canvas rendering is not byte-identical to Android drawBitmapMesh.
- Purchased scanner portraits can appear inside the iOS app; no cross-app floating character is implemented. App-local settings can select already unlocked portraits. The shop and settings selection are synchronized via the local web bridge.
- Frost Pulse is the actual v81 track, transcoded from the supplied Ogg to AAC/M4A for AVAudioPlayer. Music loops, pauses on leaving/importing/capture start and can resume when the app becomes active.
- Separate unsigned GitHub build/test workflow and manual signed-IPA/TestFlight workflow. No workflow was uploaded or run; no signing credentials are included.

## Preserved

Approved Milda image assets, existing Ratio Lab appearance and typed formation inputs, 188 candidates, history, Attack/Defense explanations, comparison, learning, planners and single mutually exclusive capture mode. Brawler filters the original city mode only. No Android code or signing keys changed.

## Verification actually performed

- Python static validator: Swift grammar, Xcode object references and source target membership, plist/entitlement/scheme structure, bundled assets, hero schemas and original arithmetic fixture.
- 13 Node tests executed successfully: all 200 quiz questions, full save/reload run, losses, corrupt/failed saves, double taps, catalogue purchases, exclusive equipment, one-time grant, reward durability and failed-write rollback.
- Production Canvas renderer executed locally for original room, combined wardrobe/theme/props and standing dance; three raster renders visually inspected. This checks the renderer, not WebKit navigation or performance.
- Android extraction compared byte-for-byte with the supplied ZIP; source SHA256 manifest included.
- 19 XCTest cases supplied, including recovery, sparse formations, stale callbacks and result timing. These have NOT been executed here.

## Remaining acceptance gates and differences

1. Xcode/Swift type checking, XCTest, app/extension embedding, signing, real-device ReplayKit/Vision memory pressure and three-report/rescan soak test. No Swift compiler or Apple SDK is installed here.
2. WKWebView navigation, file-origin persistent storage across updates, app lifecycle, shop/quiz touches and memory on iPhone. A Chromium verification attempt was blocked: no browser executable was installed and browser download failed. Renderer/unit tests do not establish end-to-end UI success.
3. Full pixel/layout comparison for all native SwiftUI screens against the approved Android designs on actual iPhone sizes. Existing native layouts and controls are an iOS port, not a claim of pixel identity. No generated replacement art.
4. Notification permission/delivery, automatic attack/defense color classification, real English report geometry, sparse colored bars and OCR recognition accuracy still need device evidence. Leading-digit recovery is not added without real fixtures.
5. Android floating overlay, exact skin-specific popup choreography, full contextual phrase dispatch/easter eggs, exact theme particle/throne-tint rendering and all Android speech/treat effects are not fully reproduced on iOS. The bundled phrase library is preserved as data. No claim of complete Android feature parity.
6. Signed IPA upload, App Store Connect app record, TestFlight processing/review/invitation. Paid membership alone does not populate the account-specific signing setup.

## Primary platform references

- https://developer.apple.com/documentation/webkit/wkwebview/loadfileurl(_:allowingreadaccessto:)
- https://developer.apple.com/documentation/webkit/wkwebsitedatastore
- https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications
- https://developer.apple.com/documentation/replaykit/rpbroadcastsamplehandler
