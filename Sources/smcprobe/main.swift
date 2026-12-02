import SMCKit

let keys = SMC.allKeys()
print("total keys: \(keys.count)")
for key in keys where key.hasPrefix("T") || key.hasPrefix("F") {
    guard let v = SMC.read(key) else { continue }
    let d = v.double.map { String(format: "%.2f", $0) } ?? "-"
    print("\(key)  [\(v.type)]  \(d)")
}
