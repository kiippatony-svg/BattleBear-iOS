import SwiftUI
import WebKit

struct TunaRoomView: View {
    @EnvironmentObject var store: AppStore
    var body: some View {
        OfflineTunaView(selectedSkin: store.state.popupSkin ?? "bear") { skin, owned in
            store.state.popupSkin = skin; store.state.ownedPopupSkins = owned; store.persist()
        }.navigationTitle("Tuna’s Wonders").navigationBarTitleDisplayMode(.inline)
    }
}
struct OfflineTunaView: UIViewRepresentable {
    var selectedSkin: String
    var onSkin: (String, [String]) -> Void
    private var safeSkin: String { ["bear","tuna_head","pumpkin_head"].contains(selectedSkin) ? selectedSkin : "bear" }
    private var bridge: String { "globalThis.NativePopup=\"\(safeSkin)\";globalThis.NativeQuiz={load:()=>localStorage.getItem('tuna-quiz-v2'),save:s=>{localStorage.setItem('tuna-quiz-v2',s);return true;},exit:()=>{location.href='../room.html'}};" }
    func makeCoordinator() -> Coordinator { Coordinator(onSkin: onSkin) }
    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.userContentController.add(context.coordinator, name: "tuna")
        context.coordinator.selectedSkin = safeSkin
        configuration.userContentController.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        let web = WKWebView(frame: .zero, configuration: configuration)
        web.navigationDelegate = context.coordinator
        web.isOpaque = false; web.backgroundColor = UIColor(red: 0.03,green: 0.08,blue: 0.16,alpha: 1)
        if let root = Bundle.main.resourceURL?.appendingPathComponent("Offline", isDirectory: true) {
            context.coordinator.root = root.standardizedFileURL
            web.loadFileURL(root.appendingPathComponent("tuna/room.html"), allowingReadAccessTo: root)
        }
        return web
    }
    func updateUIView(_ uiView: WKWebView, context: Context) {
        guard context.coordinator.selectedSkin != safeSkin else { return }
        context.coordinator.selectedSkin = safeSkin
        uiView.configuration.userContentController.removeAllUserScripts()
        uiView.configuration.userContentController.addUserScript(WKUserScript(source: bridge, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        uiView.evaluateJavaScript("globalThis.applyNativeSkin?.('\(safeSkin)')", completionHandler: nil)
    }
    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        uiView.stopLoading(); uiView.configuration.userContentController.removeScriptMessageHandler(forName: "tuna")
        uiView.navigationDelegate = nil
    }
    final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let onSkin: (String, [String]) -> Void
        var root: URL?
        var selectedSkin = "bear"
        init(onSkin: @escaping (String, [String]) -> Void) { self.onSkin = onSkin }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any],
                  let skin = body["skin"] as? String, let owned = body["owned"] as? [String],
                  ["bear","tuna_head","pumpkin_head"].contains(skin),
                  owned.allSatisfy({ ["tuna_head","pumpkin_head"].contains($0) }), skin == "bear" || owned.contains(skin) else { return }
            onSkin(skin,owned)
        }
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = navigationAction.request.url, let root,
                  url.isFileURL, url.standardizedFileURL.path.hasPrefix(root.path + "/") else { decisionHandler(.cancel); return }
            decisionHandler(.allow)
        }
    }
}
