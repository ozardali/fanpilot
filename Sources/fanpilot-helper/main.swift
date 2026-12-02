import Foundation
import Security
import SMCKit

// Launch daemon registered by the app through SMAppService. Runs as root and
// only accepts XPC connections from FanPilot signed by the same team.

final class Service: NSObject, FanHelperProtocol {
    func setFan(_ index: Int, rpm: Double, reply: @escaping @Sendable (String?) -> Void) {
        guard index >= 0, index < Hardware.fanCount(), rpm.isFinite else { return reply("Invalid fan or speed") }
        do { try Hardware.setFan(index, rpm: rpm); reply(nil) } catch { reply("\(error)") }
    }

    func setAuto(reply: @escaping @Sendable (String?) -> Void) {
        do { try Service.restoreAuto(); reply(nil) } catch { reply("\(error)") }
    }

    static func restoreAuto() throws {
        for i in 0..<Hardware.fanCount() { try Hardware.setAuto(i) }
    }
}

final class Delegate: NSObject, NSXPCListenerDelegate {
    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: FanHelperProtocol.self)
        connection.exportedObject = Service()
        // If the app quits or crashes, hand the fan back to macOS.
        connection.invalidationHandler = { try? Service.restoreAuto() }
        connection.resume()
        return true
    }
}

func ownTeamID() -> String? {
    var code: SecCode?
    var staticCode: SecStaticCode?
    var info: CFDictionary?
    guard SecCodeCopySelf([], &code) == errSecSuccess, let code,
          SecCodeCopyStaticCode(code, [], &staticCode) == errSecSuccess, let staticCode,
          SecCodeCopySigningInformation(staticCode, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess
    else { return nil }
    return (info as? [String: Any])?[kSecCodeInfoTeamIdentifier as String] as? String
}

let listener = NSXPCListener(machServiceName: fanHelperMachService)
var requirement = #"identifier "io.github.fanpilot""#
if let team = ownTeamID() {
    requirement += #" and anchor apple generic and certificate leaf[subject.OU] = ""# + team + #"""#
}
listener.setConnectionCodeSigningRequirement(requirement)
let delegate = Delegate()
listener.delegate = delegate
listener.resume()
RunLoop.main.run()
