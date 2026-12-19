import SwiftUI
import MapKit

/// What is drawn on the car screen.
struct CarRootView: View {
    @EnvironmentObject private var settings: AppSettings
    @ObservedObject private var car = CarPlayState.shared
    @ObservedObject private var web = Engines.car
    @ObservedObject private var location = LocationService.shared
    @ObservedObject private var favorites = FavoritesStore.shared

    private var scale: CGFloat { settings.carUISize.scale }

    var body: some View {
        ZStack {
            Color(.systemBackground).ignoresSafeArea()
            switch car.mode {
            case .web:
                if web.hasPage && !web.showHome {
                    WebViewContainer(webView: web.webView)
                    if !location.videoAllowed { lockOverlay }
                } else {
                    carHome
                }
            case .map:
                CarMapView(scale: scale)
            }
        }
        .preferredColorScheme(settings.colorScheme)
    }

    /// Covers the picture while the car is moving. Audio keeps playing.
    private var lockOverlay: some View {
        ZStack {
            Color.black.opacity(0.97).ignoresSafeArea()
            VStack(spacing: 12 * scale) {
                Image(systemName: location.isAuthorized ? "car.side.fill" : "location.slash.fill")
                    .font(.system(size: 44 * scale))
                    .foregroundStyle(.tint)
                Text(location.isAuthorized ? L("car.stopToWatch") : L("car.needLocation"))
                    .font(.system(size: 22 * scale, weight: .bold))
                    .multilineTextAlignment(.center)
                if location.isAuthorized {
                    Text(L("car.audioContinues"))
                        .font(.system(size: 15 * scale))
                        .foregroundStyle(.secondary)
                    Text(web.title)
                        .font(.system(size: 15 * scale, weight: .medium))
                        .lineLimit(1)
                        .padding(.top, 4)
                }
            }
            .foregroundStyle(.white)
            .padding()
        }
    }

    private var carHome: some View {
        let shown = Array(favorites.services.filter(\.starred).prefix(6))
        return VStack(spacing: 16 * scale) {
            Text("P-Play")
                .font(.system(size: 30 * scale, weight: .heavy, design: .rounded))
            HStack(spacing: 18 * scale) {
                ForEach(shown) { s in
                    VStack(spacing: 6) {
                        ServiceIcon(service: s, size: 52 * scale)
                        Text(s.name)
                            .font(.system(size: 12 * scale, weight: .medium))
                            .lineLimit(1)
                    }
                    .frame(width: 76 * scale)
                }
            }
            Text(L("car.hint"))
                .font(.system(size: 15 * scale))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }
}

struct CarMapView: View {
    @ObservedObject private var nav = NavigationStore.shared
    let scale: CGFloat
    @State private var position: MapCameraPosition = .userLocation(followsHeading: true, fallback: .automatic)

    var body: some View {
        Map(position: $position) {
            UserAnnotation()
            if let route = nav.route {
                MapPolyline(route.polyline).stroke(.blue, lineWidth: 8)
            }
            if let dest = nav.destination {
                Marker(dest.name ?? "", coordinate: dest.placemark.coordinate)
            }
        }
        .overlay(alignment: .bottomLeading) {
            if let step = nav.nextStep {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(Int(nav.distanceToNext.rounded())) \(L("nav.meters"))")
                        .font(.system(size: 24 * scale, weight: .bold))
                    Text(step.instructions)
                        .font(.system(size: 16 * scale, weight: .medium))
                        .lineLimit(2)
                }
                .foregroundStyle(.white)
                .padding(14 * scale)
                .frame(maxWidth: 320 * scale, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.green.gradient))
                .padding(12)
            }
        }
    }
}
