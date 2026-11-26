#!/usr/bin/env swift

import CoreBluetooth
import Foundation

private let classicO2RingService = CBUUID(
    string: "14839AC4-7D7E-415C-9A42-167340CF2339"
)
private let knownNameFragments = [
    "o2ring", "viatom", "checkme", "sleepu", "kidso2", "babyo2", "oxy"
]

private func scanDuration() -> TimeInterval {
    guard CommandLine.arguments.count <= 2 else {
        FileHandle.standardError.write(Data("usage: o2ring-scan.swift [seconds]\n".utf8))
        exit(2)
    }
    guard CommandLine.arguments.count == 2 else { return 15 }
    guard let seconds = Double(CommandLine.arguments[1]), (5...60).contains(seconds) else {
        FileHandle.standardError.write(Data("seconds must be between 5 and 60\n".utf8))
        exit(2)
    }
    return seconds
}

private final class O2RingScanner: NSObject, CBCentralManagerDelegate {
    private let duration: TimeInterval
    private var central: CBCentralManager!
    private var scanStarted = false
    private var matches: Set<UUID> = []
    private var allDevices: Set<UUID> = []

    init(duration: TimeInterval) {
        self.duration = duration
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)

        // Bound the command even when Bluetooth permission or hardware state stalls.
        DispatchQueue.main.asyncAfter(deadline: .now() + duration + 5) { [weak self] in
            self?.finish()
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            guard !scanStarted else { return }
            scanStarted = true
            print("Scanning for Wellue/Viatom devices for \(Int(duration)) seconds…")
            central.scanForPeripherals(
                withServices: nil,
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
            )
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
                self?.finish()
            }
        case .poweredOff:
            fail("Bluetooth is turned off.")
        case .unauthorized:
            fail("Bluetooth access was denied. Enable it for Terminal or Codex in System Settings > Privacy & Security > Bluetooth.")
        case .unsupported:
            fail("This Mac does not support Bluetooth Low Energy.")
        case .resetting, .unknown:
            break
        @unknown default:
            fail("Bluetooth entered an unknown state.")
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        allDevices.insert(peripheral.identifier)
        let advertisedName = advertisementData[CBAdvertisementDataLocalNameKey] as? String
        let name = advertisedName ?? peripheral.name ?? "unnamed"
        let services = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID] ?? []
        let normalizedName = name.lowercased()
        let isLikelyOximeter = knownNameFragments.contains {
            normalizedName.contains($0)
        } || services.contains(classicO2RingService)

        guard isLikelyOximeter, matches.insert(peripheral.identifier).inserted else {
            return
        }

        let serviceText = services.isEmpty
            ? "not advertised"
            : services.map(\.uuidString).joined(separator: ",")
        print("Found: \(name)")
        print("  identifier: \(peripheral.identifier.uuidString)")
        print("  signal: \(RSSI) dBm")
        print("  services: \(serviceText)")
    }

    private func finish() {
        central.stopScan()
        if matches.isEmpty {
            print("No Wellue/Viatom device was seen.")
            print("The Mac saw \(allDevices.count) other BLE device(s), so discovery was active.")
            print("Wake the ring, keep it nearby, and disconnect ViHealth/O2 Insight Pro before retrying.")
            exit(1)
        }
        print("Scan complete: found \(matches.count) likely device(s).")
        exit(0)
    }

    private func fail(_ message: String) -> Never {
        FileHandle.standardError.write(Data("o2ring-scan: \(message)\n".utf8))
        exit(2)
    }
}

private let scanner = O2RingScanner(duration: scanDuration())
withExtendedLifetime(scanner) {
    RunLoop.main.run()
}
