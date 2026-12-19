import SwiftUI
import MapKit

struct NavigateView: View {
    @ObservedObject private var nav = NavigationStore.shared
    @State private var position: MapCameraPosition = .userLocation(
        fallback: .region(MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 13.7563, longitude: 100.5018),
            span: MKCoordinateSpan(latitudeDelta: 12, longitudeDelta: 12))))
    @FocusState private var searchFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                searchBar
                ZStack(alignment: .bottomTrailing) {
                    Map(position: $position) {
                        UserAnnotation()
                        if let route = nav.route {
                            MapPolyline(route.polyline).stroke(.blue, lineWidth: 6)
                        }
                        if let dest = nav.destination {
                            Marker(dest.name ?? "", coordinate: dest.placemark.coordinate)
                        }
                    }
                    .mapControls { MapCompass(); MapScaleView() }

                    Button {
                        position = .userLocation(followsHeading: nav.isNavigating, fallback: .automatic)
                    } label: {
                        Image(systemName: "location.fill")
                            .font(.title3)
                            .frame(width: 52, height: 52)
                            .background(.regularMaterial, in: Circle())
                    }
                    .padding()
                }
                .overlay(alignment: .top) { resultsList }
                .overlay(alignment: .top) { maneuverBanner }
                bottomPanel
            }
            .navigationTitle(L("tab.nav"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { nav.voiceOn.toggle() } label: {
                        Image(systemName: nav.voiceOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    }
                }
            }
            .onChange(of: nav.route) { _, route in
                if let route {
                    let r = route.polyline.boundingMapRect
                    position = .rect(r.insetBy(dx: -r.size.width * 0.2, dy: -r.size.height * 0.2))
                }
            }
        }
    }

    private var searchBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(L("nav.search"), text: $nav.query)
                .focused($searchFocused)
                .submitLabel(.search)
                .onSubmit { Task { await nav.search() } }
            if nav.isBusy { ProgressView() }
            Button {
                searchFocused = false
                Task { await nav.search() }
            } label: {
                Image(systemName: "arrow.right.circle.fill").font(.title2)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18).fill(Color(.secondarySystemBackground)))
        .padding(.horizontal)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var resultsList: some View {
        if !nav.results.isEmpty {
            List(nav.results, id: \.self) { item in
                Button {
                    searchFocused = false
                    Task { await nav.select(item) }
                } label: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(item.name ?? "").foregroundStyle(.primary)
                        Text(item.placemark.title ?? "").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
            }
            .listStyle(.plain)
            .frame(maxHeight: 320)
            .clipShape(RoundedRectangle(cornerRadius: 18))
            .padding(.horizontal)
            .shadow(radius: 10)
        }
    }

    @ViewBuilder
    private var maneuverBanner: some View {
        if let step = nav.nextStep {
            HStack(spacing: 14) {
                Image(systemName: "arrow.turn.up.right").font(.title)
                VStack(alignment: .leading) {
                    Text("\(Int(nav.distanceToNext.rounded())) \(L("nav.meters"))").font(.title2.bold())
                    Text(step.instructions).font(.subheadline).lineLimit(2)
                }
                Spacer()
            }
            .padding()
            .foregroundStyle(.white)
            .background(RoundedRectangle(cornerRadius: 18).fill(Color.green.gradient))
            .padding(.horizontal)
            .padding(.top, 8)
        }
    }

    @ViewBuilder
    private var bottomPanel: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let route = nav.route {
                Text(nav.destination?.name ?? "").font(.headline).lineLimit(1)
                Text("\(Int(route.expectedTravelTime / 60)) \(L("nav.min")) • \(String(format: "%.1f", route.distance / 1000)) \(L("nav.km"))")
                    .foregroundStyle(.secondary)
                HStack {
                    Button {
                        nav.isNavigating ? nav.stop() : nav.start()
                        if nav.isNavigating { position = .userLocation(followsHeading: true, fallback: .automatic) }
                    } label: {
                        Text(nav.isNavigating ? L("nav.stop") : L("nav.start"))
                            .font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(nav.isNavigating ? .red : .green)

                    Button { CarPlayState.shared.mode = .map } label: {
                        Image(systemName: "car").frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel(L("nav.showCar"))

                    Button { nav.clear() } label: {
                        Image(systemName: "xmark").frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .accessibilityLabel(L("nav.cancel"))
                }
            } else if let error = nav.errorText {
                Text(error).foregroundStyle(.orange)
            } else {
                Text(L("nav.hint")).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(Color(.systemBackground))
    }
}
