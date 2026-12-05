# Battle Bear iOS 0.3.0 (Core v7 integration)
Source: recovered native iOS 0.2.0 app (Android v81-era artwork/layout), validated Core v6 and Android v0.9.21.156 source. Android archive was read-only.

- Local CoreV6 Swift package is linked by app, ReplayKit broadcast extension and XCTest target.
- NativeAnalysis maps validated capture counts, casualty groups and 24 stats into the exact v6 schema. Unread fields stay missing. Hero/expert pages are no longer required; hero data remains optional planning content.
- Both report details and live notifications use the Core v6 FormationAdvisor; numeric anomalies require a rescan. On reopen, only suspect draft values are discarded, not stored evidence replaced with guesses. Input-sensitive advice conservatively retains current formation while reporting the reason.
- Report ranking only uses earlier reports. Ratio Lab delegates to v156 core arithmetic. Original v6 production and shadow files are byte-identical.
- Archive owner is the foreground app; ReplayKit saves raw reports to the App Group, avoiding concurrent archive writers. Diagnostics are shadow-only; AI challengers never overwrite advice. Broadcast recommendations run on a bounded separate worker (one active, one latest pending).
- Existing SwiftUI design and assets are retained, not a complete port of every newer Android screen. No overlay over other iOS apps. No device OCR success guarantee. No Apple SDK check performed locally.
- Known scope limits: no full Android-v156 UI/feature parity; no Kotlin/Swift exhaustive parity; 5% lancer lower bound in the shipped v156 model retained; no tier/hero effects inferred. Current archive has no automatic conversion of Android user data into iOS; core provides JSON import. Apple signing and on-device ReplayKit/Vision validation remain.
- Local tests: 28 CoreV6 + 26 native bridge/legacy core XCTest cases + 13 offline resource tests. Logs in docs. Apple-specific SwiftUI, ReplayKit, Vision and app embedding are tested by the separate unsigned macOS workflow.
