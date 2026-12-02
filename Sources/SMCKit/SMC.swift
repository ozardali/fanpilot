import CSMC
import Foundation

public struct SMCValue: Sendable {
    public let key: String
    public let type: String
    public let bytes: [UInt8]

    public var double: Double? {
        switch type {
        case "flt ":
            guard bytes.count >= 4 else { return nil }
            let raw = UInt32(bytes[0]) | UInt32(bytes[1]) << 8 | UInt32(bytes[2]) << 16 | UInt32(bytes[3]) << 24
            return Double(Float(bitPattern: raw))
        case "fpe2":
            guard bytes.count >= 2 else { return nil }
            return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1])) / 4.0
        case "sp78":
            guard bytes.count >= 2 else { return nil }
            return Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))) / 256.0
        case "ui8 ":
            return bytes.first.map(Double.init)
        case "ui16":
            guard bytes.count >= 2 else { return nil }
            return Double(UInt16(bytes[0]) << 8 | UInt16(bytes[1]))
        case "ui32":
            guard bytes.count >= 4 else { return nil }
            return Double(UInt32(bytes[0]) << 24 | UInt32(bytes[1]) << 16 | UInt32(bytes[2]) << 8 | UInt32(bytes[3]))
        default:
            return nil
        }
    }
}

public enum SMCError: Error, CustomStringConvertible {
    case code(Int32, String)
    public var description: String {
        switch self {
        case let .code(c, key): return "SMC error \(c) on \(key)"
        }
    }
}

public enum SMC {
    public static func read(_ key: String) -> SMCValue? {
        var type = [CChar](repeating: 0, count: 5)
        var size: UInt32 = 0
        var bytes = [UInt8](repeating: 0, count: 32)
        let r = smc_read(key, &type, &size, &bytes)
        guard r == 0 else { return nil }
        let typeName = String(decoding: type.prefix(4).map { UInt8(bitPattern: $0) }, as: UTF8.self)
        return SMCValue(key: key, type: typeName, bytes: Array(bytes.prefix(Int(size))))
    }

    public static func double(_ key: String) -> Double? { read(key)?.double }

    public static func write(_ key: String, _ bytes: [UInt8]) throws {
        let r = smc_write(key, bytes, UInt32(bytes.count))
        if r != 0 { throw SMCError.code(r, key) }
    }

    public static func write(_ key: String, number: Double) throws {
        guard let current = read(key) else { throw SMCError.code(-3, key) }
        let bytes: [UInt8]
        switch current.type {
        case "flt ":
            let raw = Float(number).bitPattern
            bytes = [UInt8(raw & 0xff), UInt8(raw >> 8 & 0xff), UInt8(raw >> 16 & 0xff), UInt8(raw >> 24)]
        case "fpe2":
            let v = UInt16(max(0, number) * 4)
            bytes = [UInt8(v >> 8), UInt8(v & 0xff)]
        case "ui8 ":
            bytes = [UInt8(max(0, min(255, number)))]
        default:
            throw SMCError.code(-4, key)
        }
        try write(key, bytes)
    }

    public static func allKeys() -> [String] {
        let n = smc_key_count()
        var keys: [String] = []
        keys.reserveCapacity(Int(n))
        var buf = [CChar](repeating: 0, count: 5)
        for i in 0..<n where smc_key_at(i, &buf) == 0 {
            keys.append(String(decoding: buf.prefix(4).map { UInt8(bitPattern: $0) }, as: UTF8.self))
        }
        return keys
    }
}
