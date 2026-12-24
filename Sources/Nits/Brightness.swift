import Foundation
import IOKit

/// A snapshot of what the built-in display is emitting right now.
struct Reading: Equatable {
    /// Luminance of SDR white (what ordinary UI and text are shown at), in nits.
    var sdrNits: Double
    /// Luminance the panel is currently driven to for the brightest HDR pixel, in nits.
    var hdrNits: Double?
    /// Ambient light seen by the sensor, in lux.
    var lux: Double?
    /// Highest SDR white the brightness slider can reach.
    var maxSDRNits: Double?
    /// Highest luminance the panel can produce for HDR content.
    var maxPanelNits: Double?
    /// Position of the brightness slider, 0...1.
    var slider: Double?
    var autoBrightness: Bool?
}

/// Reads display luminance from corebrightnessd, the daemon that drives the
/// backlight. macOS has no public API for nits, so this uses the private
/// CoreBrightness framework and falls back to the IORegistry.
final class BrightnessReader {
    private var client: NSObject?
    private let copySel = NSSelectorFromString("copyPropertyForKey:")

    /// Consecutive reads in which the daemon answered nothing at all.
    private var silentReads = 0
    private var lastReconnect = Date.distantPast

    init() {
        client = makeClient()
    }

    private func makeClient() -> NSObject? {
        let path = "/System/Library/PrivateFrameworks/CoreBrightness.framework"
        guard let bundle = Bundle(path: path), bundle.load(),
              let cls = NSClassFromString("BrightnessSystemClient") as? NSObject.Type else { return nil }
        let c = cls.init()
        return c.responds(to: copySel) ? c : nil
    }

    /// The client does not obviously survive a restart of corebrightnessd.
    /// When it has gone completely silent for a while, make a new one, at
    /// most every 30 s so a system that never answers costs nothing.
    private func reconnectIfSilent(answered: Bool) {
        if answered {
            silentReads = 0
            return
        }
        silentReads += 1
        guard silentReads >= 6, Date().timeIntervalSince(lastReconnect) >= 30 else { return }
        lastReconnect = Date()
        silentReads = 0
        client = makeClient()
    }

    private func property(_ key: String) -> Any? {
        client?.perform(copySel, with: key)?.takeRetainedValue()
    }

    /// A numeric property; NaN and infinity count as missing.
    private func number(_ key: String) -> Double? {
        guard let v = (property(key) as? NSNumber)?.doubleValue, v.isFinite else { return nil }
        return v
    }

    func read() -> Reading? {
        // Only the built-in panel reports its luminance. With the lid closed
        // the daemon stops reporting, and the registry keeps a stale level
        // for the dark panel, so there is nothing truthful to show.
        if lidIsClosed() { return nil }

        // Without CoreBrightness, the display driver's level is all there is.
        guard client != nil else {
            return registrySDRNits().map { Reading(sdrNits: $0) }
        }

        // The daemon reports the lid state whether it is open or closed, so
        // no answer here means the connection itself is dead.
        let clamshell = property("CBClamshellState") as? NSNumber
        reconnectIfSilent(answered: clamshell != nil)
        if clamshell?.boolValue == true { return nil }
        if let builtIn = property("CBDisplayIsBuiltIn") as? NSNumber, !builtIn.boolValue {
            return nil
        }

        let txn = property("BrightnessTransaction") as? [String: Any]
        func t(_ key: String) -> Double? {
            guard let v = (txn?[key] as? NSNumber)?.doubleValue, v.isFinite else { return nil }
            return v
        }

        // If a macOS update renames these keys, the registry still has a level.
        guard let sdr = number("NitsPhysical") ?? t("SDR.Nits") ?? registrySDRNits() else {
            return nil
        }

        return Reading(
            sdrNits: sdr,
            hdrNits: t("HDR.Nits"),
            // The transaction's Lux is from the last brightness change and
            // goes stale; AggregatedLux follows the sensor.
            lux: number("AggregatedLux") ?? t("Lux"),
            maxSDRNits: number("DisplayNitsMaxSDR"),
            maxPanelNits: number("DisplayNitsMaxPanel"),
            slider: number("DisplayServicesBrightness"),
            autoBrightness: (property("CBAutoBrightnessEnabled") as? NSNumber)?.boolValue
        )
    }

    /// The lid state from the power manager, independent of CoreBrightness.
    private func lidIsClosed() -> Bool {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return false }
        defer { IOObjectRelease(root) }
        let state = IORegistryEntryCreateCFProperty(
            root, "AppleClamshellState" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
        return (state as? Bool) == true
    }

    /// Fallback when CoreBrightness has no answer: the backlight level the
    /// display driver publishes, as 16.16 fixed-point nits. It includes HDR headroom, so it can read higher than
    /// SDR white while HDR content is on screen.
    private func registrySDRNits() -> Double? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(
            kIOMainPortDefault, IOServiceMatching("IOMobileFramebufferShim"), &iterator
        ) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        var result: Double?
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func prop(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?
                    .takeRetainedValue()
            }
            if (prop("external") as? Bool) == true { continue }
            if let level = prop("IOMFBBrightnessLevel") as? NSNumber, level.doubleValue.isFinite {
                result = level.doubleValue / 65536
            }
        }
        return result
    }
}
