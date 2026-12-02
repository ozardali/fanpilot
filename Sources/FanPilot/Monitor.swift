import Foundation
import Observation
import ServiceManagement
import SMCKit

enum FanMode: String, CaseIterable, Identifiable {
    case auto, fixed, curve
    var id: String { rawValue }
    var title: String {
        switch self {
        case .auto: "Auto"
        case .fixed: "Fixed RPM"
        case .curve: "By temperature"
        }
    }
}

@MainActor
@Observable
final class Monitor {
    var menuLabel = "--°"

    var temps = Temperatures()
    var fans: [FanInfo] = []
    var lastError: String?

    var mode: FanMode { didSet { save(); applyNow(); reschedule() } }

    var panelOpen = false {
        didSet {
            guard panelOpen != oldValue else { return }
            if panelOpen { refreshHelperStatus(); tick() }
            reschedule()
        }
    }
    var fixedRPM: Double { didSet { save() } }
    var curveLow: Double { didSet { save() } }
    var curveHigh: Double { didSet { save() } }

    let helper = HelperClient()
    @ObservationIgnored private var smooth: Temperatures?
    @ObservationIgnored private var lastSample: Date?
    private var hottest: Double? { smooth?.cpuHottest }
    @ObservationIgnored private var timer: Timer?
    private var lastSentRPM: Double?
    private let defaults = UserDefaults.standard

    var fanMin: Double { fans.first?.min ?? 1200 }
    var fanMax: Double { fans.first?.max ?? 7200 }

    var helperStatus: SMAppService.Status = .notRegistered

    func enableFanControl() {
        do { try helper.enable(); lastError = nil } catch { lastError = "\(error.localizedDescription)" }
        refreshHelperStatus()
    }

    func refreshHelperStatus() {
        let s = helper.status
        guard s != helperStatus else { return }
        helperStatus = s
        if s == .enabled { applyNow() }
    }

    init() {
        mode = FanMode(rawValue: defaults.string(forKey: "mode") ?? "") ?? .auto
        fixedRPM = defaults.object(forKey: "fixedRPM") as? Double ?? 3000
        curveLow = defaults.object(forKey: "curveLow") as? Double ?? 55
        curveHigh = defaults.object(forKey: "curveHigh") as? Double ?? 85
        helperStatus = helper.status
        refresh(publishPanel: true)
        reschedule()
        applyNow()
    }

    private func reschedule() {
        let interval: TimeInterval = panelOpen || mode == .curve ? 2 : 5
        if timer?.timeInterval == interval { return }
        timer?.invalidate()
        let t = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        t.tolerance = interval * 0.2  // lets macOS coalesce wakeups
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func save() {
        defaults.set(mode.rawValue, forKey: "mode")
        defaults.set(fixedRPM, forKey: "fixedRPM")
        defaults.set(curveLow, forKey: "curveLow")
        defaults.set(curveHigh, forKey: "curveHigh")
    }

    private func refresh(publishPanel: Bool) {
        // ~6 s smoothing, independent of the polling interval.
        let now = Date()
        let dt = lastSample.map { now.timeIntervalSince($0) } ?? 0
        lastSample = now
        let raw = Hardware.temperatures()
        smooth = smooth.map { $0.smoothed(toward: raw, alpha: 1 - exp(-dt / 6)) } ?? raw
        let newTemps = smooth!.rounded()
        let newFans = Hardware.fans()

        let t = newTemps.cpuAverage.map { "\(Int($0.rounded()))°" } ?? "--°"
        let rpm = Int(newFans.first?.rpm ?? 0)
        let label = rpm > 0 ? "\(t) \(rpm) RPM" : t
        if label != menuLabel { menuLabel = label }

        guard publishPanel else { return }
        if newTemps != temps { temps = newTemps }
        if newFans != fans { fans = newFans }
    }

    private func tick() {
        // Notice the Login Items switch while the panel is open.
        if panelOpen && helperStatus != .enabled { refreshHelperStatus() }
        refresh(publishPanel: panelOpen)
        if mode == .curve { applyCurve() }
    }

    func applyNow() {
        lastSentRPM = nil
        switch mode {
        case .auto:
            if fans.contains(where: \.isManual) { send { try self.helper.auto() } } else { lastError = nil }
        case .fixed: sendRPM(fixedRPM)
        case .curve: applyCurve()
        }
    }

    private func applyCurve() {
        guard let t = hottest else { return }
        if t < curveLow {
            if lastSentRPM != 0 {
                lastSentRPM = 0
                send { try self.helper.auto() }
            }
            return
        }
        let span = max(curveHigh - curveLow, 1)
        let ratio = min(max((t - curveLow) / span, 0), 1)
        sendRPM(fanMin + (fanMax - fanMin) * ratio)
    }

    private func sendRPM(_ rpm: Double) {
        let rounded = (rpm / 100).rounded() * 100
        if let last = lastSentRPM, abs(last - rounded) < 150 { return }
        lastSentRPM = rounded
        send { try self.helper.set(rpm: rounded) }
    }

    private func send(_ op: @escaping () throws -> Void) {
        do {
            try op()
            lastError = nil
        } catch {
            lastError = "\(error)"
            lastSentRPM = nil
        }
    }

    func shutdown() {
        timer?.invalidate()
        if mode != .auto { try? helper.auto() }
    }
}
