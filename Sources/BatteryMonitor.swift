import IOKit

/// IORegistry から外部 Magic Mouse のバッテリー残量を取得する。
/// メニューを開いたタイミングでのみ呼ぶため、ポーリングやキャッシュは持たない。
enum BatteryMonitor {
    private static let knownMagicMouseProductIDs: Set<Int> = [617, 781, 803]

    /// 外部マウスのバッテリー残量（%）。未接続または取得不能なら nil。
    static func mouseBatteryPercent() -> Int? {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("AppleDeviceManagementHIDEventService")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var service = IOIteratorNext(iterator)
        while service != 0 {
            let currentService = service
            service = IOIteratorNext(iterator)
            defer { IOObjectRelease(currentService) }

            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(
                    currentService,
                    key as CFString,
                    kCFAllocatorDefault,
                    0
                )?.takeRetainedValue()
            }

            let builtIn = property("Built-In") as? Bool ?? false
            let name = property("Product") as? String ?? ""
            let vendor = property("VendorID") as? Int
            let productID = property("ProductID") as? Int
            let knownDevice = (vendor == 76 || vendor == 0x05ac)
                && productID.map { knownMagicMouseProductIDs.contains($0) } == true
            guard !builtIn, knownDevice || name.localizedCaseInsensitiveContains("Magic Mouse"),
                  let percent = property("BatteryPercent") as? Int, (0...100).contains(percent) else { continue }
            return percent
        }
        return nil
    }
}
