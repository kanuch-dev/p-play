import CarPlay
import SwiftUI
import Combine

/// CarPlay entry point. P-Play registers as a navigation-category app so CarPlay gives it
/// a full-screen window (CPWindow) where the web view and map are drawn.
/// CarPlay does not send touches to that window, so control is done with
/// the map-template buttons (and the phone remote in the "In car" tab).
final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var carWindow: CPWindow?
    private let mapTemplate = CPMapTemplate()
    private var bag = Set<AnyCancellable>()

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didConnect interfaceController: CPInterfaceController,
                                  to window: CPWindow) {
        self.interfaceController = interfaceController
        self.carWindow = window

        let root = CarRootView().environmentObject(AppSettings.shared)
        window.rootViewController = UIHostingController(rootView: root)

        mapTemplate.automaticallyHidesNavigationBar = false
        rebuildButtons(mode: CarPlayState.shared.mode)
        interfaceController.setRootTemplate(mapTemplate, animated: false, completion: nil)

        CarPlayState.shared.connected = true
        LocationService.shared.start()

        CarPlayState.shared.$mode
            .removeDuplicates()
            .sink { [weak self] mode in self?.rebuildButtons(mode: mode) }
            .store(in: &bag)
        AppSettings.shared.$language
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.rebuildButtons(mode: CarPlayState.shared.mode) }
            .store(in: &bag)
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene,
                                  didDisconnect interfaceController: CPInterfaceController,
                                  from window: CPWindow) {
        CarPlayState.shared.connected = false
        bag.removeAll()
        self.interfaceController = nil
        self.carWindow = nil
    }

    // MARK: Buttons

    private func rebuildButtons(mode: CarMode) {
        let sites = CPBarButton(title: L("car.sites")) { [weak self] _ in self?.showSites() }
        let more = CPBarButton(title: L("car.more")) { [weak self] _ in self?.showMore() }
        let toggle = CPBarButton(title: mode == .web ? L("car.map") : L("car.web")) { _ in
            CarPlayState.shared.mode = (mode == .web) ? .map : .web
        }
        mapTemplate.leadingNavigationBarButtons = [sites, more]
        mapTemplate.trailingNavigationBarButtons = [toggle]

        if mode == .web {
            mapTemplate.mapButtons = [
                mapButton("playpause.fill") { Engines.car.togglePlay() },
                mapButton("chevron.up") { Engines.car.scroll(by: -400) },
                mapButton("chevron.down") { Engines.car.scroll(by: 400) },
                mapButton("arrow.up.left.and.arrow.down.right") { Engines.car.toggleVideoFill() }
            ]
        } else {
            mapTemplate.mapButtons = []
        }
    }

    private func mapButton(_ symbol: String, _ action: @escaping () -> Void) -> CPMapButton {
        let button = CPMapButton { _ in action() }
        button.image = UIImage(systemName: symbol,
                               withConfiguration: UIImage.SymbolConfiguration(pointSize: 22, weight: .semibold))
        return button
    }

    // MARK: Lists

    private func showSites() {
        let services = FavoritesStore.shared.services
        let items: [CPListItem] = services.map { service in
            let item = CPListItem(text: service.name,
                                  detailText: service.host,
                                  image: UIImage(systemName: service.starred ? "star.fill" : "globe"))
            item.handler = { [weak self] _, completion in
                Engines.car.load(service.url)
                CarPlayState.shared.mode = .web
                self?.interfaceController?.popToRootTemplate(animated: true, completion: nil)
                completion()
            }
            return item
        }
        let template = CPListTemplate(title: L("car.sites"), sections: [CPListSection(items: items)])
        interfaceController?.pushTemplate(template, animated: true, completion: nil)

        // Load the sites' favicons in the background.
        Task {
            for (index, service) in services.enumerated() {
                guard let url = service.faviconURL,
                      let (data, _) = try? await URLSession.shared.data(from: url),
                      let image = UIImage(data: data) else { continue }
                items[index].setImage(image)
            }
        }
    }

    private func showMore() {
        let web = Engines.car
        let settings = AppSettings.shared
        func item(_ key: String, _ symbol: String, _ action: @escaping () -> Void) -> CPListItem {
            let i = CPListItem(text: L(key), detailText: nil, image: UIImage(systemName: symbol))
            i.handler = { [weak self] _, completion in
                action()
                self?.interfaceController?.popToRootTemplate(animated: true, completion: nil)
                completion()
            }
            return i
        }
        let sizeItem = item("car.size", "textformat.size") {
            let all = CarUISize.allCases
            let next = all[(all.firstIndex(of: settings.carUISize)! + 1) % all.count]
            settings.carUISize = next
        }
        sizeItem.setDetailText(L(settings.carUISize.titleKey))

        let items = [
            item("car.home", "house.fill") { web.goHome() },
            item("car.back", "chevron.left") { web.goBack() },
            item("car.forward", "chevron.right") { web.goForward() },
            item("car.reload", "arrow.clockwise") { web.reload() },
            item("car.rewind", "gobackward.10") { web.seek(by: -10) },
            item("car.ff", "goforward.10") { web.seek(by: 10) },
            item("car.pause", "pause.fill") { web.pauseAll() },
            sizeItem
        ]
        let template = CPListTemplate(title: L("car.more"), sections: [CPListSection(items: items)])
        interfaceController?.pushTemplate(template, animated: true, completion: nil)
    }
}
