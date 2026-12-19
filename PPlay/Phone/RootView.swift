import SwiftUI
import WebKit

struct RootView: View {
    @EnvironmentObject private var settings: AppSettings
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            BrowserView()
                .tabItem { Label(L("tab.browser"), systemImage: "globe") }
                .tag(0)
            InCarView()
                .tabItem { Label(L("tab.car"), systemImage: "car") }
                .tag(1)
            NavigateView()
                .tabItem { Label(L("tab.nav"), systemImage: "map") }
                .tag(2)
            SettingsView()
                .tabItem { Label(L("tab.settings"), systemImage: "slider.horizontal.3") }
                .tag(3)
        }
        .id(settings.language) // re-render all labels when the language changes
    }
}

/// Hosts a shared WKWebView inside SwiftUI.
struct WebViewContainer: UIViewRepresentable {
    let webView: WKWebView
    func makeUIView(context: Context) -> WKWebView { webView }
    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

struct ServiceIcon: View {
    let service: WebService
    var size: CGFloat = 60

    var body: some View {
        AsyncImage(url: service.faviconURL) { phase in
            if let image = phase.image {
                image.resizable().scaledToFit()
                    .padding(size * 0.16)
                    .frame(width: size, height: size)
                    .background(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(.white))
            } else {
                Text(String(service.name.prefix(1)))
                    .font(.system(size: size * 0.45, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .frame(width: size, height: size)
                    .background(RoundedRectangle(cornerRadius: size * 0.24, style: .continuous).fill(service.tint.gradient))
            }
        }
        .frame(width: size, height: size)
    }
}

struct ServiceTile: View {
    let service: WebService

    var body: some View {
        VStack(spacing: 10) {
            ServiceIcon(service: service, size: 58)
            Text(service.name)
                .font(.subheadline.weight(.medium))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .padding(.horizontal, 6)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemBackground)))
        .overlay(alignment: .topTrailing) {
            if service.starred {
                Image(systemName: "star.fill")
                    .font(.caption)
                    .foregroundStyle(.tint)
                    .padding(10)
            }
        }
        .contentShape(RoundedRectangle(cornerRadius: 22))
    }
}
