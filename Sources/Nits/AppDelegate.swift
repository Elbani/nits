import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let reader = BrightnessReader()
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var last: Reading??

    private let panel = TilesView()
    private let loginItem = NSMenuItem(
        title: "Launch at Login", action: #selector(toggleLaunchAtLogin), keyEquivalent: "")

    func applicationDidFinishLaunching(_ notification: Notification) {
        // New status items are added at the far left, where a crowded menu bar
        // (or the notch) hides them. On first launch, ask for a spot near the
        // system items instead; after that, wherever it gets ⌘-dragged sticks.
        let positionKey = "NSStatusItem Preferred Position Nits"
        if UserDefaults.standard.object(forKey: positionKey) == nil {
            UserDefaults.standard.set(350.0, forKey: positionKey)
        }
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.autosaveName = "Nits"
        if let button = statusItem.button {
            button.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        }

        let menu = NSMenu()
        menu.delegate = self
        menu.autoenablesItems = false
        let panelItem = NSMenuItem()
        panelItem.view = panel
        menu.addItem(panelItem)
        menu.addItem(.separator())
        loginItem.target = self
        menu.addItem(loginItem)
        menu.addItem(.separator())
        let versionItem = NSMenuItem(title: "Nits \(appVersion)", action: nil, keyEquivalent: "")
        versionItem.isEnabled = false
        menu.addItem(versionItem)
        menu.addItem(NSMenuItem(
            title: "Quit Nits", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu

        refresh()
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.refresh() }
        timer.tolerance = 0.1
        // .common keeps the numbers live while the menu is open.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        switch SMAppService.mainApp.status {
        case .enabled: loginItem.state = .on
        case .requiresApproval: loginItem.state = .mixed
        default: loginItem.state = .off
        }
        refresh()
    }

    private func refresh() {
        let reading = reader.read()
        if let last, last == reading { return }
        last = reading

        guard let r = reading else {
            statusItem.button?.title = "—"
            panel.show(message: "No built-in display brightness available")
            return
        }

        statusItem.button?.title = "\(fmt(r.sdrNits)) nits"

        var tiles = [Tile(name: "SDR white", value: fmt(r.sdrNits), unit: "nits",
                          detail: r.maxSDRNits.map { "of \(fmt($0))" } ?? "")]
        if let hdr = r.hdrNits {
            tiles.append(Tile(name: "HDR peak", value: fmt(hdr), unit: "nits",
                              detail: r.maxPanelNits.map { "of \(fmt($0))" } ?? ""))
        }
        if let slider = r.slider {
            tiles.append(Tile(name: "Slider", value: whole(slider * 100), unit: "%",
                              detail: r.autoBrightness.map { $0 ? "auto-brightness on" : "auto-brightness off" } ?? ""))
        }
        if let lux = r.lux {
            tiles.append(Tile(name: "Ambient light", value: fmt(lux), unit: "lux"))
        }
        panel.show(tiles)
    }

    /// Whole nits, but keep one decimal when very dim so 0.5 and 1.4 differ.
    private func fmt(_ value: Double) -> String {
        value < 10 ? String(format: "%.1f", value) : whole(value)
    }

    /// Rounds for display without trapping on NaN, infinity or huge values.
    private func whole(_ value: Double) -> String {
        Int(exactly: value.rounded()).map(String.init) ?? "—"
    }

    @objc private func toggleLaunchAtLogin() {
        let service = SMAppService.mainApp
        if service.status == .enabled {
            do { try service.unregister() } catch { showAlert("Couldn't turn off Launch at Login", error.localizedDescription) }
            return
        }

        // A login item points at wherever the app is now; from a disk image
        // that path is gone as soon as the image is ejected.
        if Bundle.main.bundlePath.hasPrefix("/Volumes/") {
            showAlert("Move Nits to Applications first",
                      "Nits is running from a disk image. Drag it to the Applications folder, open it from there, then turn on Launch at Login.")
            return
        }

        // register() throws while approval is pending, so judge by the status.
        let failure: Error?
        do { try service.register(); failure = nil } catch { failure = error }
        switch service.status {
        case .enabled:
            break
        case .requiresApproval:
            showAlert("Allow Nits in Login Items",
                      "Nits is turned off under Login Items in System Settings. Turn it on there to launch it at login.")
            SMAppService.openSystemSettingsLoginItems()
        default:
            showAlert("Couldn't turn on Launch at Login",
                      failure?.localizedDescription ?? "macOS did not register Nits as a login item.")
        }
    }

    private func showAlert(_ title: String, _ text: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = text
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }
}
