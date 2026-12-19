import SwiftUI

struct BrowserView: View {
    @ObservedObject private var engine = Engines.phone
    @EnvironmentObject private var favorites: FavoritesStore
    @EnvironmentObject private var settings: AppSettings

    @State private var address = ""
    @State private var starredOnly = false
    @State private var showingAdd = false
    @State private var newName = ""
    @State private var newURL = ""
    @State private var toast: String?
    @FocusState private var addressFocused: Bool

    private var visible: [WebService] {
        starredOnly ? favorites.services.filter(\.starred) : favorites.services
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .top) {
                if engine.showHome {
                    homeGrid
                } else {
                    WebViewContainer(webView: engine.webView)
                    if engine.isLoading {
                        ProgressView(value: engine.progress).progressViewStyle(.linear)
                    }
                }
            }
            .frame(maxHeight: .infinity)
            addressBar
            toolbar
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 18).padding(.vertical, 10)
                    .background(.thinMaterial, in: Capsule())
                    .padding(.top, 12)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .alert(L("fav.add"), isPresented: $showingAdd) {
            TextField(L("fav.name"), text: $newName)
            TextField("URL", text: $newURL)
                .keyboardType(.URL)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button(L("common.cancel"), role: .cancel) {}
            Button(L("common.add")) { favorites.add(name: newName, url: newURL) }
        }
        .onChange(of: engine.currentURL) { _, url in
            if !addressFocused { address = url?.absoluteString ?? "" }
        }
    }

    // MARK: Home grid

    private var homeGrid: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("browser.title")).font(.system(size: 40, weight: .bold))
                    Label(settings.desktopMode ? L("browser.desktop") : L("browser.mobile"),
                          systemImage: settings.desktopMode ? "desktopcomputer" : "iphone")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 12)

                HStack {
                    Text(L("browser.open")).font(.title2.bold())
                    Spacer()
                    Button { withAnimation { starredOnly.toggle() } } label: {
                        Label(L("browser.favs"), systemImage: starredOnly ? "star.fill" : "star")
                            .font(.subheadline.weight(.medium))
                    }
                }

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 3), spacing: 14) {
                    ForEach(visible) { service in
                        ServiceTile(service: service)
                            .onTapGesture { engine.load(service.url) }
                            .contextMenu {
                                Button { favorites.toggleStar(service) } label: {
                                    Label(service.starred ? L("fav.unstar") : L("fav.star"),
                                          systemImage: service.starred ? "star.slash" : "star")
                                }
                                Button { sendToCar(service.url) } label: {
                                    Label(L("fav.sendCar"), systemImage: "car")
                                }
                                Button(role: .destructive) { favorites.remove(service) } label: {
                                    Label(L("fav.delete"), systemImage: "trash")
                                }
                            }
                    }
                    Button {
                        newName = ""; newURL = ""; showingAdd = true
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: "plus")
                                .font(.system(size: 26, weight: .semibold))
                                .frame(width: 58, height: 58)
                                .background(RoundedRectangle(cornerRadius: 14).strokeBorder(style: StrokeStyle(lineWidth: 2, dash: [6])))
                            Text(L("common.add")).font(.subheadline.weight(.medium))
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 18)
                        .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.bottom, 20)
        }
        .scrollDismissesKeyboard(.immediately)
    }

    // MARK: Address bar & toolbar

    private var addressBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(L("browser.placeholder"), text: $address)
                .focused($addressFocused)
                .keyboardType(.webSearch)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.go)
                .onSubmit {
                    engine.open(address)
                    addressFocused = false
                }
            Button {
                engine.isLoading ? engine.stop() : engine.reload()
            } label: {
                Image(systemName: engine.isLoading ? "xmark" : "arrow.clockwise")
            }
            .disabled(!engine.hasPage)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Capsule().fill(Color(.secondarySystemBackground)))
        .padding(.horizontal)
        .padding(.top, 8)
    }

    private var toolbar: some View {
        HStack {
            toolButton("chevron.left", enabled: engine.canGoBack || (engine.showHome && engine.hasPage)) { engine.goBack() }
            toolButton("chevron.right", enabled: engine.canGoForward && !engine.showHome) { engine.goForward() }
            toolButton("house.fill", enabled: true) { engine.goHome() }
            toolButton("car.fill", enabled: engine.hasPage && !engine.showHome) { sendToCar(engine.currentURL) }
            Menu {
                Button { sendToCar(engine.currentURL) } label: { Label(L("menu.sendCar"), systemImage: "car") }
                    .disabled(!engine.hasPage)
                Button {
                    newName = engine.title
                    newURL = engine.currentURL?.absoluteString ?? ""
                    showingAdd = true
                } label: { Label(L("menu.addFav"), systemImage: "star") }
                    .disabled(!engine.hasPage)
                Button { engine.reload() } label: { Label(L("menu.reload"), systemImage: "arrow.clockwise") }
                Toggle(isOn: $settings.desktopMode) { Label(L("set.desktop"), systemImage: "desktopcomputer") }
                if let url = engine.currentURL, engine.hasPage {
                    ShareLink(item: url) { Label(L("menu.share"), systemImage: "square.and.arrow.up") }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.title3)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 6)
    }

    private func toolButton(_ symbol: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .disabled(!enabled)
    }

    private func sendToCar(_ url: URL?) {
        guard let url else { return }
        Engines.car.load(url)
        CarPlayState.shared.mode = .web
        engine.pauseAll()
        withAnimation { toast = L("browser.sent") }
        Task {
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation { toast = nil }
        }
    }
}
