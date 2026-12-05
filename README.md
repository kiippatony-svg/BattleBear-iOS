# Battle Bear iOS — Core v7 native integration

The iOS port is independent of Android. This branch contains SwiftUI, ReplayKit, Apple Vision and the tested native Core v6 package wired into the app. The original iOS artwork/resources are in a lossless, SHA256-verified bundle split into 93 Git blobs to fit the available GitHub upload interface.

Run `python3 scripts/unpack_v7.py` at the repository root after clone to reconstruct the full Xcode project and resources. The unsigned iOS workflow does this automatically, then tests the Core v6 package, the integration, web resource tests and performs a simulator build/test. Signing/TestFlight is a separate manual workflow.

The latest fully tested core uses Android v0.9.21.156 mathematics, while the native iOS UI is based on the recovered v81-era app; full Android screen parity and real-device OCR still require verification. See docs/V7-INTEGRATION.md.
