import AppKit
import Observation

@MainActor
final class DesktopCoordinator {
    private let model: AppModel
    private var controllers: [UUID: DesktopItemController] = [:]

    init(model: AppModel) {
        self.model = model
    }

    func start() {
        model.setDisplays(DisplayCatalog.current())
        observe()
    }

    func displaysChanged() {
        model.setDisplays(DisplayCatalog.current())
    }

    func refreshAll() {
        controllers.values.forEach { $0.refreshNow() }
    }

    func suspend() {
        controllers.values.forEach { $0.suspend() }
    }

    func resume() {
        controllers.values.forEach { $0.resume() }
    }

    func closeAll() {
        controllers.values.forEach { $0.close() }
        controllers.removeAll()
    }

    private func observe() {
        withObservationTracking {
            sync()
        } onChange: { [weak self] in
            Task { @MainActor in
                self?.observe()
            }
        }
    }

    private func sync() {
        let items = model.items
        let isEditing = model.isEditing
        let ids = Set(items.map(\.id))
        for (id, controller) in controllers where !ids.contains(id) {
            controller.close()
            controllers[id] = nil
        }
        for item in items {
            let controller = controllers[item.id] ?? makeController(for: item)
            controllers[item.id] = controller
            controller.apply(item, frame: model.frame(for: item), isEditing: isEditing)
        }
    }

    private func makeController(for item: DesktopItem) -> DesktopItemController {
        DesktopItemController(
            item: item,
            onStatus: { [weak self] id, status in
                self?.model.setStatus(status, for: id)
            },
            onFrameCommit: { [weak self] id, frame in
                self?.model.commitFrame(frame, for: id)
            }
        )
    }
}
