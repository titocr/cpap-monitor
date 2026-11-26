#!/usr/bin/env swift

import CoreBluetooth
import Foundation

private let serviceUUID = CBUUID(string: "14839AC4-7D7E-415C-9A42-167340CF2339")
private let notifyUUID = CBUUID(string: "0734594A-A8E7-4B1A-A6B1-CD5243059A57")
private let writeUUID = CBUUID(string: "8B00ACE7-EB0B-49B0-BBE9-9AEE0A26E1A3")
private let arguments = Array(CommandLine.arguments.dropFirst())
guard arguments.count == 1 ||
      (arguments.count == 3 && arguments[1] == "--sync-time" && !arguments[2].isEmpty) else {
    FileHandle.standardError.write(Data(
        "usage: o2ring-info.swift DEVICE [--sync-time EXPECTED_SERIAL]\n".utf8
    ))
    exit(2)
}
private let targetName = arguments[0]
private let expectedSerial = arguments.count == 3 ? arguments[2] : nil
private let clockTolerance: TimeInterval = 3

private let clockFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = .current
    formatter.dateFormat = "yyyy-MM-dd,HH:mm:ss"
    formatter.isLenient = false
    return formatter
}()

private func packet(_ command: UInt8, payload: Data = Data()) -> Data {
    var result = Data([
        0xaa, command, ~command, 0, 0,
        UInt8(payload.count & 0xff), UInt8(payload.count >> 8)
    ])
    result.append(payload)
    result.append(crc8(result))
    return result
}

private func crc8(_ bytes: Data) -> UInt8 {
    var crc: UInt8 = 0
    for byte in bytes {
        let value = crc ^ byte
        var next: UInt8 = 0
        if value & 0x01 != 0 { next = 0x07 }
        if value & 0x02 != 0 { next ^= 0x0e }
        if value & 0x04 != 0 { next ^= 0x1c }
        if value & 0x08 != 0 { next ^= 0x38 }
        if value & 0x10 != 0 { next ^= 0x70 }
        if value & 0x20 != 0 { next ^= 0xe0 }
        if value & 0x40 != 0 { next ^= 0xc7 }
        if value & 0x80 != 0 { next ^= 0x89 }
        crc = next
    }
    return crc
}

private final class O2RingInfo: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private enum Phase {
        case readingInitial
        case waitingForSync
        case verifying
    }

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var notifyCharacteristic: CBCharacteristic?
    private var writeCharacteristic: CBCharacteristic?
    private var writeType: CBCharacteristicWriteType?
    private var response = Data()
    private var phase = Phase.readingInitial
    private var scanStarted = false
    private var infoRequestSentAt: Date?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 45) { [weak self] in
            guard let self else { return }
            if self.scanStarted && self.peripheral == nil {
                self.fail("Timed out waiting for the ring advertisement.", exitCode: 3)
            }
            self.fail("Timed out during Bluetooth initialization, connection, or ring communication.")
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            scanStarted = true
            print("Looking for \(targetName)…")
            central.scanForPeripherals(withServices: nil, options: [
                CBCentralManagerScanOptionAllowDuplicatesKey: false
            ])
        case .poweredOff:
            fail("Bluetooth is turned off.")
        case .unauthorized:
            fail("Bluetooth access was denied.")
        case .unsupported:
            fail("Bluetooth Low Energy is unavailable.")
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
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String)
            ?? peripheral.name
            ?? ""
        guard name.caseInsensitiveCompare(targetName) == .orderedSame else { return }

        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        print("Found \(name) at \(RSSI) dBm; connecting…")
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        print("Connected; discovering services…")
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        fail("Connection failed: \(error?.localizedDescription ?? "unknown error")")
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        if error != nil {
            fail("The ring disconnected before responding.")
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil else { fail("Service discovery failed.") }
        guard let service = peripheral.services?.first(where: { $0.uuid == serviceUUID }) else {
            fail("The classic O2Ring service was not found.")
        }
        peripheral.discoverCharacteristics([notifyUUID, writeUUID], for: service)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard error == nil else { fail("Characteristic discovery failed.") }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == notifyUUID { notifyCharacteristic = characteristic }
            if characteristic.uuid == writeUUID {
                writeCharacteristic = characteristic
                if characteristic.properties.contains(.write) {
                    writeType = .withResponse
                } else if characteristic.properties.contains(.writeWithoutResponse) {
                    writeType = .withoutResponse
                }
            }
        }
        guard let notifyCharacteristic, writeCharacteristic != nil, writeType != nil else {
            fail("The required O2Ring characteristics were not found.")
        }
        peripheral.setNotifyValue(true, for: notifyCharacteristic)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, characteristic.isNotifying else {
            fail("Could not enable O2Ring responses.")
        }
        sendInfoRequest(peripheral)
    }

    private func sendInfoRequest(_ peripheral: CBPeripheral) {
        print("Requesting device information and stored-file list…")
        infoRequestSentAt = Date()
        send(packet(0x14), to: peripheral)
    }

    private func send(_ data: Data, to peripheral: CBPeripheral) {
        guard let writeCharacteristic, let writeType else { fail("No writable ring characteristic.") }
        for (index, offset) in stride(from: 0, to: data.count, by: 20).enumerated() {
            let chunk = data.subdata(in: offset..<min(offset + 20, data.count))
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(index) * 0.03) {
                peripheral.writeValue(chunk, for: writeCharacteristic, type: writeType)
            }
        }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        if let error { fail("The ring command failed: \(error.localizedDescription)") }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, let value = characteristic.value else {
            fail("The O2Ring response could not be read.")
        }
        response.append(value)
        processResponseBuffer(peripheral)
    }

    private func processResponseBuffer(_ peripheral: CBPeripheral) {
        while true {
            guard let header = response.firstIndex(of: 0x55) else {
                response.removeAll(keepingCapacity: true)
                return
            }
            if header > response.startIndex { response = Data(response[header...]) }
            guard response.count >= 8 else { return }

            let payloadLength = Int(response[5]) | (Int(response[6]) << 8)
            guard payloadLength <= 8192 else {
                response = Data(response.dropFirst())
                continue
            }
            let totalLength = 8 + payloadLength
            guard response.count >= totalLength else { return }
            let packet = Data(response.prefix(totalLength))
            response = Data(response.dropFirst(totalLength))
            guard packet[0] == 0x55, packet[2] == (packet[1] ^ 0xff) else { continue }
            guard crc8(packet.dropLast()) == packet.last else { continue }
            guard packet[1] == 0 else { fail("The ring returned status \(packet[1]).") }
            let receivedAt = Date()
            if case .waitingForSync = phase {
                phase = .verifying
                sendInfoRequest(peripheral)
                continue
            }
            var payload = Data(packet.dropFirst(7).dropLast())
            while payload.last == 0 { payload.removeLast() }
            guard let object = try? JSONSerialization.jsonObject(with: payload),
                  let info = object as? [String: Any] else {
                fail("The INFO response was not valid JSON.")
            }
            handleInfo(info, receivedAt: receivedAt, peripheral: peripheral)
        }
    }

    private func handleInfo(
        _ info: [String: Any], receivedAt: Date, peripheral: CBPeripheral
    ) {
        guard let sentAt = infoRequestSentAt,
              let ringTimeText = info["CurTIME"] as? String,
              let ringTime = clockFormatter.date(from: ringTimeText) else {
            fail("The ring did not report a valid CurTIME; clock status is unknown.")
        }
        let midpoint = sentAt.addingTimeInterval(receivedAt.timeIntervalSince(sentAt) / 2)
        let offset = ringTime.timeIntervalSince(midpoint)
        let direction = offset < 0 ? "behind" : "ahead of"
        if case .readingInitial = phase {
            printInfo(info)
        } else {
            print("Clock read-back:")
        }
        print("  Mac local time: \(clockFormatter.string(from: midpoint)) \(TimeZone.current.abbreviation() ?? "")")
        print("  ring time:      \(ringTimeText)")
        print(String(format: "  ring is %.1f seconds %@ the Mac", abs(offset), direction))

        if case .verifying = phase {
            guard abs(offset) <= clockTolerance else {
                fail("Clock sync did not verify within \(Int(clockTolerance)) seconds.")
            }
            print("Clock sync verified; stored recordings were not changed.")
            central.cancelPeripheralConnection(peripheral)
            exit(0)
        }

        guard let expectedSerial else {
            central.cancelPeripheralConnection(peripheral)
            exit(0)
        }
        guard info["SN"] as? String == expectedSerial else {
            fail("Serial number does not match; refusing to set the clock.")
        }
        guard abs(offset) > clockTolerance else {
            print("Clock is within \(Int(clockTolerance)) seconds; no sync needed.")
            central.cancelPeripheralConnection(peripheral)
            exit(0)
        }
        let stateIsStandby = (info["CurState"] as? Int) == 0 ||
            (info["CurState"] as? String) == "0"
        guard stateIsStandby else {
            fail("The ring is not in standby; refusing to set the clock during a recording.")
        }
        let localTime = clockFormatter.string(from: Date())
        let payload = Data("{\"SetTIME\":\"\(localTime)\"}".utf8)
        print("Setting ring clock to Mac local time \(localTime)…")
        phase = .waitingForSync
        send(packet(0x16, payload: payload), to: peripheral)
    }

    private func printInfo(_ info: [String: Any]) {
        print("O2Ring information:")
        for key in info.keys.sorted() where key != "FileList" {
            print("  \(key): \(info[key]!)")
        }
        let rawFiles = info["FileList"] as? String ?? ""
        let files = rawFiles.split(separator: ",").map(String.init)
        print("  stored files: \(files.count)")
        for file in files { print("    \(file)") }
    }

    private func fail(_ message: String, exitCode: Int32 = 1) -> Never {
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        FileHandle.standardError.write(Data("o2ring-info: \(message)\n".utf8))
        exit(exitCode)
    }
}

private let probe = O2RingInfo()
withExtendedLifetime(probe) {
    RunLoop.main.run()
}
