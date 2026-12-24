import AppKit
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let reader = BrightnessReader()
    private var statusItem: NSStatusItem!
    private var timer: Timer?
    private var last: Reading??

    private let sdrItem = NSMenuItem()
    private let hdrItem = NSMenuItem()
    private let sliderItem = NSMenuItem()
    private let luxItem = NSMenuItem()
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
        for item in [sdrItem, hdrItem, sliderItem, luxItem] {
            item.isEnabled = false
            menu.addItem(item)
        }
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
        loginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        refresh()
    }

    private func refresh() {
        let reading = reader.read()
        if let last, last == reading { return }
        last = reading

        guard let r = reading else {
            statusItem.button?.title = "—"
            sdrItem.title = "No built-in display brightness available"
            for item in [hdrItem, sliderItem, luxItem] { item.isHidden = true }
            return
        }

        statusItem.button?.title = "\(fmt(r.sdrNits)) nits"

        sdrItem.title = "SDR white: \(fmt(r.sdrNits)) nits" + (r.maxSDRNits.map { " of \(fmt($0))" } ?? "")

        if let hdr = r.hdrNits {
            hdrItem.title = "HDR peak: \(fmt(hdr)) nits" + (r.maxPanelNits.map { " of \(fmt($0))" } ?? "")
        }
        hdrItem.isHidden = r.hdrNits == nil

        if let slider = r.slider {
            let auto = r.autoBrightness.map { $0 ? " (auto on)" : " (auto off)" } ?? ""
            sliderItem.title = "Slider: \(whole(slider * 100))%" + auto
        }
        sliderItem.isHidden = r.slider == nil

        if let lux = r.lux { luxItem.title = "Ambient light: \(fmt(lux)) lux" }
        luxItem.isHidden = r.lux == nil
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
        do {
            if service.status == .enabled {
                try service.unregister()
            } else {
                try service.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "Couldn't change Launch at Login"
            alert.informativeText = error.localizedDescription
            NSApp.activate(ignoringOtherApps: true)
            alert.runModal()
        }
    }
}
