import WebKit
import Combine
import SwiftUI

/// A WKWebView plus its observable state. One engine for the iPhone, one for the car screen.
@MainActor
final class WebEngine: NSObject, ObservableObject {
    static let desktopUserAgent =
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Safari/605.1.15"

    let webView: WKWebView

    @Published var canGoBack = false
    @Published var canGoForward = false
    @Published var isLoading = false
    @Published var progress: Double = 0
    @Published var title = ""
    @Published var currentURL: URL?
    @Published var hasPage = false
    @Published var showHome = true
    @Published var videoFilled = false

    private var bag = Set<AnyCancellable>()

    init(followsCarZoom: Bool = false) {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.allowsPictureInPictureMediaPlayback = true
        config.websiteDataStore = .default()
        webView = WKWebView(frame: .zero, configuration: config)
        super.init()

        webView.allowsBackForwardNavigationGestures = true
        webView.isInspectable = true
        webView.navigationDelegate = self
        webView.uiDelegate = self

        webView.publisher(for: \.canGoBack).assign(to: &$canGoBack)
        webView.publisher(for: \.canGoForward).assign(to: &$canGoForward)
        webView.publisher(for: \.isLoading).assign(to: &$isLoading)
        webView.publisher(for: \.estimatedProgress).assign(to: &$progress)
        webView.publisher(for: \.title).map { $0 ?? "" }.assign(to: &$title)
        webView.publisher(for: \.url).assign(to: &$currentURL)

        let settings = AppSettings.shared
        applyUserAgent(settings.desktopMode)
        settings.$desktopMode
            .dropFirst()
            .removeDuplicates()
            .sink { [weak self] on in
                guard let self else { return }
                self.applyUserAgent(on)
                if self.hasPage { self.webView.reload() }
            }
            .store(in: &bag)

        if followsCarZoom {
            settings.$carUISize
                .sink { [weak self] size in self?.webView.pageZoom = size.scale }
                .store(in: &bag)
        }
    }

    private func applyUserAgent(_ desktop: Bool) {
        webView.customUserAgent = desktop ? Self.desktopUserAgent : nil
    }

    // MARK: Navigation

    func load(_ url: URL?) {
        guard let url else { return }
        showHome = false
        hasPage = true
        videoFilled = false
        webView.load(URLRequest(url: url))
    }

    func open(_ input: String) { load(URLResolver.resolve(input)) }

    func goBack() {
        if showHome && hasPage { showHome = false } else { webView.goBack() }
    }
    func goForward() { webView.goForward() }
    func reload() { webView.reload() }
    func stop() { webView.stopLoading() }
    func goHome() {
        pauseAll()
        showHome = true
    }

    // MARK: Media / page control (used by the car buttons and the phone remote)

    func run(_ script: String) { webView.evaluateJavaScript(script, completionHandler: nil) }

    func togglePlay() { run(Scripts.togglePlay) }
    func pauseAll() { run(Scripts.pauseAll) }
    func seek(by seconds: Int) {
        run("(function(){var v=document.querySelector('video');if(v){v.currentTime=Math.max(0,v.currentTime+(\(seconds)));}})()")
    }
    func scroll(by dy: Int) {
        run("window.scrollBy({top:\(dy),behavior:'smooth'})")
    }
    func toggleVideoFill() {
        webView.evaluateJavaScript(Scripts.toggleFill) { [weak self] result, _ in
            self?.videoFilled = (result as? Bool) ?? false
        }
    }
}

extension WebEngine: WKNavigationDelegate, WKUIDelegate {
    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        preferences.preferredContentMode = AppSettings.shared.desktopMode ? .desktop : .mobile
        // Stay inside P-Play: don't jump out to the YouTube / Spotify apps or the App Store.
        if let scheme = navigationAction.request.url?.scheme?.lowercased(),
           !["http", "https", "about", "blob", "data"].contains(scheme) {
            return (.cancel, preferences)
        }
        return (.allow, preferences)
    }

    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        // Open target=_blank links in the same view.
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            webView.load(URLRequest(url: url))
        }
        return nil
    }

    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        videoFilled = false
    }
}

@MainActor
enum Engines {
    static let phone = WebEngine()
    static let car = WebEngine(followsCarZoom: true)
}

enum Scripts {
    static let togglePlay = #"""
    (function(){
      var m=Array.from(document.querySelectorAll('video,audio'));
      if(!m.length) return 'none';
      var v=m.find(function(x){return !x.paused})||m[0];
      if(v.paused){v.play();return 'play'}
      v.pause();return 'pause';
    })()
    """#

    static let pauseAll = #"""
    (function(){document.querySelectorAll('video,audio').forEach(function(x){try{x.pause()}catch(e){}})})()
    """#

    /// Stretches the main video to fill the whole screen (toggle). Returns true when filled.
    static let toggleFill = #"""
    (function(){
      var id='pplay-fill';
      var old=document.getElementById(id);
      if(old){old.remove();return false}
      var vids=Array.from(document.querySelectorAll('video'));
      if(!vids.length) return false;
      var v=vids.sort(function(a,b){return (b.clientWidth*b.clientHeight)-(a.clientWidth*a.clientHeight)})[0];
      document.querySelectorAll('[data-pplay]').forEach(function(x){x.removeAttribute('data-pplay')});
      v.setAttribute('data-pplay','1');
      var s=document.createElement('style');
      s.id=id;
      s.textContent='video[data-pplay]{position:fixed!important;top:0!important;left:0!important;width:100vw!important;height:100vh!important;max-width:none!important;max-height:none!important;z-index:2147483647!important;background:#000!important;object-fit:contain!important}';
      document.head.appendChild(s);
      return true;
    })()
    """#
}
