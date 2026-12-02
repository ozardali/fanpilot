import Foundation

/// `sudo -n` only works once scripts/install-helper.sh has added the sudoers rule.
struct HelperClient {
    static let path = "/usr/local/libexec/fanpilot-helper"

    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    var isInstalled: Bool {
        FileManager.default.fileExists(atPath: Self.path)
            && FileManager.default.fileExists(atPath: "/etc/sudoers.d/fanpilot")
    }

    func set(rpm: Double, fan: Int = 0) throws {
        try run(["set", String(fan), String(Int(rpm))])
    }

    func auto() throws {
        try run(["auto"])
    }

    private func run(_ args: [String]) throws {
        guard FileManager.default.fileExists(atPath: Self.path) else {
            throw Failure(description: "Helper is not installed")
        }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        p.arguments = ["-n", Self.path] + args
        let err = Pipe()
        p.standardError = err
        p.standardOutput = FileHandle.nullDevice
        try p.run()
        p.waitUntilExit()
        if p.terminationStatus != 0 {
            let msg = String(decoding: err.fileHandleForReading.readDataToEndOfFile(), as: UTF8.self)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw Failure(description: msg.isEmpty ? "Helper failed" : msg)
        }
    }
}
