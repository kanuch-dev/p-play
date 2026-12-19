import SwiftUI

struct InCarView: View {
    @ObservedObject private var car = CarPlayState.shared
    @ObservedObject private var carWeb = Engines.car
    @ObservedObject private var location = LocationService.shared

    @State private var showGuide = false
    @State private var showPicker = false
    @State private var showCheck = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    statusCard
                    remoteCard
                    rowButton(icon: "play.rectangle.fill", title: L("car.pick")) { showPicker = true }
                    rowButton(icon: "info.circle", title: L("car.check")) { showCheck = true }
                    Label(L("car.safety"), systemImage: "lock.shield")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
                .padding()
            }
            .navigationTitle(L("tab.car"))
        }
        .sheet(isPresented: $showGuide) { GuideView() }
        .sheet(isPresented: $showPicker) { CarSitePicker() }
        .sheet(isPresented: $showCheck) { ReadinessView() }
    }

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(car.connected ? L("car.connected") : L("car.notConnected"),
                      systemImage: car.connected ? "checkmark.circle.fill" : "circle.dashed")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(car.connected ? .green : .secondary)
                    .padding(.horizontal, 12).padding(.vertical, 7)
                    .background(Capsule().fill(Color(.tertiarySystemFill)))
                Spacer()
                Image(systemName: "iphone.radiowaves.left.and.right").foregroundStyle(.tint)
                Image(systemName: "car.side.fill").foregroundStyle(.tint)
            }
            Text(L("car.connectTitle")).font(.title.bold())
            Text(L("car.connectSub")).foregroundStyle(.secondary)
            if car.connected {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("car.nowShowing")).font(.caption).foregroundStyle(.secondary)
                    Text(carWeb.hasPage && !carWeb.showHome ? (carWeb.title.isEmpty ? (carWeb.currentURL?.host ?? "") : carWeb.title) : L("car.nothing"))
                        .font(.headline).lineLimit(1)
                }
            }
            Button { showGuide = true } label: {
                Text(L("car.guide"))
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Color(.secondarySystemBackground)))
    }

    /// Phone remote for the car screen (for the passenger).
    private var remoteCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L("car.remote")).font(.headline)
                Spacer()
                Picker("", selection: $car.mode) {
                    Text(L("car.web")).tag(CarMode.web)
                    Text(L("car.map")).tag(CarMode.map)
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
            }
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 4), spacing: 12) {
                remote("chevron.left") { carWeb.goBack() }
                remote("gobackward.10") { carWeb.seek(by: -10) }
                remote("playpause.fill") { carWeb.togglePlay() }
                remote("goforward.10") { carWeb.seek(by: 10) }
                remote("chevron.up") { carWeb.scroll(by: -400) }
                remote("chevron.down") { carWeb.scroll(by: 400) }
                remote(carWeb.videoFilled ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right") { carWeb.toggleVideoFill() }
                remote("house.fill") { carWeb.goHome() }
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemBackground)))
        .disabled(!car.connected)
        .opacity(car.connected ? 1 : 0.5)
    }

    private func remote(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.title3)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color(.tertiarySystemFill)))
        }
        .buttonStyle(.plain)
    }

    private func rowButton(icon: String, title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon).font(.title3).foregroundStyle(.tint).frame(width: 30)
                Text(title).font(.headline).foregroundStyle(.primary)
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 18)
            .frame(minHeight: 64)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color(.secondarySystemBackground)))
        }
        .buttonStyle(.plain)
    }
}

struct CarSitePicker: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var favorites: FavoritesStore
    @State private var urlText = ""

    var body: some View {
        NavigationStack {
            List {
                Section(L("car.openURL")) {
                    HStack {
                        TextField("youtube.com", text: $urlText)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .onSubmit(openTyped)
                        Button(L("car.open"), action: openTyped).disabled(urlText.isEmpty)
                    }
                }
                Section(L("browser.open")) {
                    ForEach(favorites.services) { s in
                        Button { open(s.url) } label: {
                            HStack(spacing: 14) {
                                ServiceIcon(service: s, size: 36)
                                VStack(alignment: .leading) {
                                    Text(s.name).foregroundStyle(.primary)
                                    Text(s.host).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(L("car.pick"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("common.done")) { dismiss() } } }
        }
    }

    private func openTyped() { open(URLResolver.resolve(urlText)) }

    private func open(_ url: URL?) {
        guard let url else { return }
        Engines.car.load(url)
        CarPlayState.shared.mode = .web
        dismiss()
    }
}

struct GuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                ForEach(1...5, id: \.self) { i in
                    HStack(alignment: .top, spacing: 14) {
                        Text("\(i)")
                            .font(.headline)
                            .frame(width: 30, height: 30)
                            .background(Circle().fill(Color.accentColor.opacity(0.2)))
                        Text(L("guide.\(i)"))
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle(L("car.guide"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("common.done")) { dismiss() } } }
        }
    }
}

struct ReadinessView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var car = CarPlayState.shared
    @ObservedObject private var location = LocationService.shared
    @StateObject private var network = NetworkMonitor()

    private var iosOK: Bool { ProcessInfo.processInfo.operatingSystemVersion.majorVersion >= 18 }

    var body: some View {
        NavigationStack {
            List {
                row(L("check.ios") + " " + UIDevice.current.systemVersion, ok: iosOK)
                row(L("check.location"), ok: location.isAuthorized)
                row(L("check.network"), ok: network.online)
                row(L("check.audio"), ok: true)
                row(L("check.carplay"), ok: car.connected)
                Section {
                    Text(L("check.entitlementSub")).font(.footnote).foregroundStyle(.secondary)
                } header: { Text(L("check.entitlement")) }
                if !location.isAuthorized {
                    Button(L("check.openSettings")) {
                        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                    }
                }
            }
            .navigationTitle(L("car.check"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(L("common.done")) { dismiss() } } }
            .onDisappear { network.stop() }
        }
    }

    private func row(_ title: String, ok: Bool) -> some View {
        HStack {
            Text(title)
            Spacer()
            Image(systemName: ok ? "checkmark.circle.fill" : "xmark.circle.fill")
                .foregroundStyle(ok ? .green : .orange)
        }
    }
}
