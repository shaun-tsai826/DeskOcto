import Foundation
import IOKit

/// 讀取 Mac 的硬體感測器（SMC）。只讀不寫，不需要額外權限。
final class SMC {
    enum Result: Equatable {
        case missing    // 這台 Mac 沒有這個感測器
        case failed     // 有感測器，但讀取失敗
        case value(Double)
    }

    /// 連線一次後重複使用；連不上時是 nil。
    static let shared = SMC()

    private let connection: io_connect_t

    private init?() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        var c: io_connect_t = 0
        guard IOServiceOpen(service, mach_task_self_, 0, &c) == kIOReturnSuccess else { return nil }
        connection = c
    }

    func read(_ key: String) -> Result {
        guard let info = call(key: key, command: 9) else { return .failed }
        if info[Offset.result] == 132 { return .missing }     // 132：找不到這個 key
        guard info[Offset.result] == 0 else { return .failed }
        let size = Self.uint32(info, Offset.size)
        guard let data = call(key: key, command: 5, size: size), data[Offset.result] == 0,
              let v = Self.decode(type: Self.uint32(info, Offset.type),
                                  bytes: Array(data[Offset.bytes...].prefix(Int(size)))) else { return .failed }
        return .value(v)
    }

    /// 找出名稱是這些開頭、格式是 flt 的感測器。要把全部名稱問一遍，比較慢，結果請存起來重複使用。
    func floatKeys(prefixes: [String]) -> [String] {
        guard case .value(let count) = read("#KEY") else { return [] }
        return (0..<UInt32(count)).compactMap { i in
            guard let found = call(key: "", command: 8, index: i), found[Offset.result] == 0 else { return nil }
            let name = String(decoding: found[Offset.key..<Offset.key + 4].reversed(), as: UTF8.self)
            guard prefixes.contains(where: name.hasPrefix),
                  let info = call(key: name, command: 9), info[Offset.result] == 0,
                  Self.uint32(info, Offset.type) == Self.code("flt ") else { return nil }
            return name
        }
    }

    /// 只處理用得到的格式：整數、Intel Mac 溫度用的 sp78（有正負號，低 8 位是小數）、M 系列溫度用的 flt（小數）。
    static func decode(type: UInt32, bytes: [UInt8]) -> Double? {
        switch type {
        case code("ui8 ") where bytes.count == 1: return Double(bytes[0])
        case code("ui32") where bytes.count == 4: return Double(bytes.reduce(UInt32(0)) { $0 << 8 | UInt32($1) })
        case code("flt ") where bytes.count == 4:   // 和其他格式相反，低位在前
            return Double(Float(bitPattern: bytes.reversed().reduce(UInt32(0)) { $0 << 8 | UInt32($1) }))
        case code("sp78") where bytes.count == 2:
            return Double(Int16(bitPattern: UInt16(bytes[0]) << 8 | UInt16(bytes[1]))) / 256
        default: return nil
        }
    }

    static func code(_ s: String) -> UInt32 { s.utf8.reduce(0) { $0 << 8 | UInt32($1) } }

    // MARK: 和驅動程式溝通的 80 位元組資料，欄位位置固定

    private enum Offset {
        static let key = 0, size = 28, type = 32, result = 40, command = 42, index = 44, bytes = 48, total = 80
    }

    private func call(key: String, command: UInt8, size: UInt32 = 0, index: UInt32 = 0) -> [UInt8]? {
        var input = [UInt8](repeating: 0, count: Offset.total), output = input
        input.withUnsafeMutableBytes {
            $0.storeBytes(of: Self.code(key), toByteOffset: Offset.key, as: UInt32.self)
            $0.storeBytes(of: size, toByteOffset: Offset.size, as: UInt32.self)
            $0.storeBytes(of: index, toByteOffset: Offset.index, as: UInt32.self)
        }
        input[Offset.command] = command
        var length = Offset.total
        guard IOConnectCallStructMethod(connection, 2, input, Offset.total, &output, &length) == kIOReturnSuccess,
              length == Offset.total else { return nil }
        return output
    }

    private static func uint32(_ b: [UInt8], _ offset: Int) -> UInt32 {
        b.withUnsafeBytes { $0.load(fromByteOffset: offset, as: UInt32.self) }
    }
}
