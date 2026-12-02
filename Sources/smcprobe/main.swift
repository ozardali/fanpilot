import Foundation
import SMCKit

if CommandLine.arguments.dropFirst().first == "cpu" {
    func f(_ v: Double?) -> String { v.map { String(format: "%.1f", $0) } ?? "-" }
    _ = Hardware.temperatures()
    for _ in 0..<10 {
        let t = Hardware.temperatures()
        print("avg=\(f(t.cpuAverage)) P=\(f(t.performance)) E=\(f(t.efficiency)) hot=\(f(t.cpuHottest)) bat=\(f(t.battery))")
        Thread.sleep(forTimeInterval: 2)
    }
    exit(0)
}

let keys = SMC.allKeys()
print("total keys: \(keys.count)")
for key in keys where key.hasPrefix("T") || key.hasPrefix("F") {
    guard let v = SMC.read(key) else { continue }
    let d = v.double.map { String(format: "%.2f", $0) } ?? "-"
    print("\(key)  [\(v.type)]  \(d)")
}
