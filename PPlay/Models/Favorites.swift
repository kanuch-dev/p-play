import SwiftUI

struct WebService: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var urlString: String
    var starred: Bool = false

    var url: URL? { URL(string: urlString) }
    var host: String { url?.host ?? urlString }
    /// The site's own favicon, loaded at runtime.
    var faviconURL: URL? { URL(string: "https://www.google.com/s2/favicons?sz=128&domain=\(host)") }

    var tint: Color {
        let palette: [Color] = [.red, .orange, .pink, .purple, .indigo, .blue, .teal, .green]
        let sum = name.unicodeScalars.reduce(0) { $0 + Int($1.value) }
        return palette[sum % palette.count]
    }
}

@MainActor
final class FavoritesStore: ObservableObject {
    static let shared = FavoritesStore()

    @Published var services: [WebService] { didSet { save() } }
    private let key = "services.v1"

    private init() {
        if let data = UserDefaults.standard.data(forKey: key),
           let saved = try? JSONDecoder().decode([WebService].self, from: data) {
            services = saved
        } else {
            services = Self.defaults
        }
    }

    static let defaults: [WebService] = [
        WebService(name: "YouTube", urlString: "https://www.youtube.com", starred: true),
        WebService(name: "YouTube Music", urlString: "https://music.youtube.com", starred: true),
        WebService(name: "Spotify", urlString: "https://open.spotify.com", starred: true),
        WebService(name: "TikTok", urlString: "https://www.tiktok.com", starred: true),
        WebService(name: "Twitch", urlString: "https://www.twitch.tv", starred: true),
        WebService(name: "Netflix", urlString: "https://www.netflix.com"),
        WebService(name: "Disney+", urlString: "https://www.disneyplus.com"),
        WebService(name: "Apple TV+", urlString: "https://tv.apple.com"),
        WebService(name: "Prime Video", urlString: "https://www.primevideo.com")
    ]

    private func save() {
        if let data = try? JSONEncoder().encode(services) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func toggleStar(_ s: WebService) {
        if let i = services.firstIndex(where: { $0.id == s.id }) { services[i].starred.toggle() }
    }

    func remove(_ s: WebService) {
        services.removeAll { $0.id == s.id }
    }

    func add(name: String, url: String) {
        guard let resolved = URLResolver.resolve(url) else { return }
        let title = name.trimmingCharacters(in: .whitespaces).isEmpty ? (resolved.host ?? url) : name
        services.append(WebService(name: title, urlString: resolved.absoluteString))
    }

    func resetDefaults() { services = Self.defaults }
}

enum URLResolver {
    /// Turns typed text into a URL: full URL, bare domain, or a Google search.
    static func resolve(_ raw: String) -> URL? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        if let u = URL(string: s), let scheme = u.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            return u
        }
        if !s.contains(" "), s.contains("."), let u = URL(string: "https://" + s) {
            return u
        }
        var c = URLComponents(string: "https://www.google.com/search")!
        c.queryItems = [URLQueryItem(name: "q", value: s)]
        return c.url
    }
}
