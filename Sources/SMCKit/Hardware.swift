import Darwin
import Foundation

public struct FanInfo: Sendable, Identifiable, Equatable {
    public let id: Int
    public let rpm: Double
    public let target: Double
    public let min: Double
    public let max: Double
    /// 0 = macOS, 1 = forced to the target RPM.
    public let mode: Int
    public var isManual: Bool { mode != 0 }
}

public struct Temperatures: Sendable, Equatable {
    public var performance: Double?
    public var efficiency: Double?
    public var cpuAverage: Double?
    public var cpuHottest: Double?
    public var battery: Double?

    public init(performance: Double? = nil, efficiency: Double? = nil, cpuAverage: Double? = nil,
                cpuHottest: Double? = nil, battery: Double? = nil) {
        self.performance = performance
        self.efficiency = efficiency
        self.cpuAverage = cpuAverage
        self.cpuHottest = cpuHottest
        self.battery = battery
    }

    public func smoothed(toward new: Temperatures, alpha: Double) -> Temperatures {
        func ema(_ old: Double?, _ new: Double?) -> Double? {
            guard let new else { return old }
            guard let old else { return new }
            return old + (new - old) * alpha
        }
        return Temperatures(
            performance: ema(performance, new.performance),
            efficiency: ema(efficiency, new.efficiency),
            cpuAverage: ema(cpuAverage, new.cpuAverage),
            cpuHottest: ema(cpuHottest, new.cpuHottest),
            battery: ema(battery, new.battery)
        )
    }

    public func rounded() -> Temperatures {
        func r(_ v: Double?) -> Double? { v.map { ($0 * 10).rounded() / 10 } }
        return Temperatures(performance: r(performance), efficiency: r(efficiency),
                            cpuAverage: r(cpuAverage), cpuHottest: r(cpuHottest), battery: r(battery))
    }
}

public enum Hardware {
    public static func fanCount() -> Int { Int(SMC.double("FNum") ?? 0) }

    public static func fans() -> [FanInfo] {
        (0..<fanCount()).map { i in
            FanInfo(
                id: i,
                rpm: SMC.double("F\(i)Ac") ?? 0,
                target: SMC.double("F\(i)Tg") ?? 0,
                min: SMC.double("F\(i)Mn") ?? 0,
                max: SMC.double("F\(i)Mx") ?? 0,
                mode: Int(SMC.double("F\(i)Md") ?? 0)
            )
        }
    }

    // Tp?a / Te?a are the per-core averages. The b/x/z variants are short-term
    // peaks that jump by up to 10 °C between reads.
    nonisolated(unsafe) private static var coreKeys: (p: [String], e: [String])?

    private static func discoverCoreKeys() -> (p: [String], e: [String]) {
        if let coreKeys { return coreKeys }
        var p: [String] = [], e: [String] = []
        for k in SMC.allKeys() {
            let c = Array(k)
            guard c.count == 4, c[0] == "T", c[3] == "a", c[1] == "p" || c[1] == "e" else { continue }
            guard let v = SMC.double(k), v > 1, v < 130 else { continue }
            if c[1] == "p" { p.append(k) } else { e.append(k) }
        }
        coreKeys = (p, e)
        return (p, e)
    }

    public static func temperatures() -> Temperatures {
        func read(_ keys: [String]) -> [Double] { keys.compactMap { SMC.double($0) }.filter { $0 > 1 && $0 < 130 } }
        func mean(_ v: [Double]) -> Double? { v.isEmpty ? nil : v.reduce(0, +) / Double(v.count) }
        let keys = discoverCoreKeys()
        let p = read(keys.p), e = read(keys.e)
        let battery = ["TB0T", "TB1T", "TB2T"].compactMap { SMC.double($0) }.first { $0 > 1 }
        return Temperatures(performance: mean(p), efficiency: mean(e), cpuAverage: mean(p + e),
                            cpuHottest: (p + e).max(), battery: battery)
    }

    public static func setFan(_ index: Int, rpm: Double) throws {
        let mn = SMC.double("F\(index)Mn") ?? 0
        let mx = SMC.double("F\(index)Mx") ?? rpm
        try SMC.write("F\(index)Md", number: 1)
        try SMC.write("F\(index)Tg", number: Swift.min(Swift.max(rpm, mn), mx))
    }

    public static func setAuto(_ index: Int) throws {
        try SMC.write("F\(index)Md", number: 0)
    }
}
