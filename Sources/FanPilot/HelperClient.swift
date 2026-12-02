import Foundation
import ServiceManagement
import SMCKit

/// Registers the bundled launch daemon with SMAppService and talks to it over XPC.
@MainActor
final class HelperClient {
    struct Failure: Error, CustomStringConvertible {
        let description: String
    }

    private let service = SMAppService.daemon(plistName: "io.github.fanpilot.helper.plist")
    private var connection: NSXPCConnection?

    var status: SMAppService.Status { service.status }

    /// Registering again is safe; it also recovers a daemon that was approved
    /// but left disabled, for example after an uninstall and reinstall.
    func enable() throws {
        do {
            try service.register()
        } catch where service.status == .requiresApproval {
            // Already registered and waiting for the user; just show the settings.
        }
        if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    func disable() {
        connection?.invalidate()
        connection = nil
        try? service.unregister()
    }

    func set(rpm: Double, fan: Int = 0) throws {
        try call { $0.setFan(fan, rpm: rpm, reply: $1) }
    }

    func auto() throws {
        try call { $0.setAuto(reply: $1) }
    }

    private func call(_ body: (FanHelperProtocol, @escaping @Sendable (String?) -> Void) -> Void) throws {
        guard status == .enabled else { throw Failure(description: "Fan control is not enabled") }
        let box = ResultBox()
        let proxy = proxyConnection().synchronousRemoteObjectProxyWithErrorHandler { error in
            box.message = error.localizedDescription
        }
        guard let helper = proxy as? FanHelperProtocol else { throw Failure(description: "Helper is not available") }
        body(helper) { box.message = $0 }
        if let message = box.message {
            connection?.invalidate()
            connection = nil
            throw Failure(description: message)
        }
    }

    private func proxyConnection() -> NSXPCConnection {
        if let connection { return connection }
        let c = NSXPCConnection(machServiceName: fanHelperMachService, options: .privileged)
        c.remoteObjectInterface = NSXPCInterface(with: FanHelperProtocol.self)
        c.invalidationHandler = { [weak self] in Task { @MainActor in self?.connection = nil } }
        c.resume()
        connection = c
        return c
    }
}

private final class ResultBox: @unchecked Sendable {
    var message: String?
}
