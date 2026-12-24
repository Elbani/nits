import AppKit

/// The version from Info.plist; "dev" when run outside the app bundle.
let appVersion = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "dev"

if CommandLine.arguments.contains("--version") {
    print("Nits \(appVersion)")
    exit(0)
}

// `Nits --print` prints one reading and exits, for scripts and debugging.
if CommandLine.arguments.contains("--print") {
    if let r = BrightnessReader().read() {
        print("sdr_nits=\(r.sdrNits)")
        if let v = r.hdrNits { print("hdr_nits=\(v)") }
        if let v = r.slider { print("slider=\(v)") }
        if let v = r.lux { print("lux=\(v)") }
        exit(0)
    }
    FileHandle.standardError.write(Data("no built-in display brightness available\n".utf8))
    exit(1)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
