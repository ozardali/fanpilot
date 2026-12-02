import Foundation
import SMCKit

func fail(_ msg: String) -> Never {
    FileHandle.standardError.write(Data((msg + "\n").utf8))
    exit(1)
}

let args = Array(CommandLine.arguments.dropFirst())
let fanCount = Hardware.fanCount()

func fanIndex(_ s: String) -> Int {
    guard let i = Int(s), i >= 0, i < fanCount else { fail("invalid fan index: \(s)") }
    return i
}

do {
    switch args.first {
    case "set":
        guard args.count == 3, let rpm = Double(args[2]), rpm.isFinite else { fail("usage: set <fan> <rpm>") }
        try Hardware.setFan(fanIndex(args[1]), rpm: rpm)
    case "auto":
        let targets = args.count > 1 ? [fanIndex(args[1])] : Array(0..<fanCount)
        for i in targets { try Hardware.setAuto(i) }
    case "status":
        for f in Hardware.fans() {
            print("fan\(f.id) rpm=\(Int(f.rpm)) target=\(Int(f.target)) min=\(Int(f.min)) max=\(Int(f.max)) mode=\(f.mode)")
        }
    default:
        fail("usage: fanpilot-helper set <fan> <rpm> | auto [fan] | status")
    }
} catch {
    fail("\(error)\(getuid() != 0 ? " (needs root)" : "")")
}
