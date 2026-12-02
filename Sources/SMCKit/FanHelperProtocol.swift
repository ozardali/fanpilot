import Foundation

public let fanHelperMachService = "io.github.fanpilot.helper"

/// XPC interface of the privileged helper. Replies carry an error message, or nil on success.
@objc public protocol FanHelperProtocol {
    func setFan(_ index: Int, rpm: Double, reply: @escaping @Sendable (String?) -> Void)
    func setAuto(reply: @escaping @Sendable (String?) -> Void)
}
