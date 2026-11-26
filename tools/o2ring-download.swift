#!/usr/bin/env swift

import CoreBluetooth
import Foundation

private let serviceUUID = CBUUID(string: "14839AC4-7D7E-415C-9A42-167340CF2339")
private let notifyUUID = CBUUID(string: "0734594A-A8E7-4B1A-A6B1-CD5243059A57")
private let writeUUID = CBUUID(string: "8B00ACE7-EB0B-49B0-BBE9-9AEE0A26E1A3")

guard CommandLine.arguments.count == 4 else {
    FileHandle.standardError.write(Data("usage: o2ring-download.swift DEVICE SESSION OUTPUT\n".utf8))
    exit(2)
}
private let targetName = CommandLine.arguments[1]
private let sessionName = CommandLine.arguments[2]
private let outputURL = URL(fileURLWithPath: CommandLine.arguments[3])
guard sessionName.range(of: #"^\d{14}$"#, options: .regularExpression) != nil else {
    FileHandle.standardError.write(Data("session must be a 14-digit name from the ring's file list\n".utf8))
    exit(2)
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

private func command(_ code: UInt8, block: UInt16 = 0, payload: Data = Data()) -> Data {
    var packet = Data([
        0xaa, code, ~code,
        UInt8(block & 0xff), UInt8(block >> 8),
        UInt8(payload.count & 0xff), UInt8(payload.count >> 8)
    ])
    packet.append(payload)
    packet.append(crc8(packet))
    return packet
}

private enum TransferState {
    case opening
    case reading(UInt16)
    case closing
}

private final class O2RingDownload: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var writeType: CBCharacteristicWriteType?
    private var response = Data()
    private var contents = Data()
    private var expectedSize = 0
    private var state = TransferState.opening

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 90) { [weak self] in
            self?.fail("Transfer timed out.")
        }
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn else {
            if central.state != .unknown && central.state != .resetting {
                fail("Bluetooth is unavailable.")
            }
            return
        }
        print("Looking for \(targetName)…")
        central.scanForPeripherals(withServices: nil)
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String)
            ?? peripheral.name ?? ""
        guard name.caseInsensitiveCompare(targetName) == .orderedSame else { return }
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        print("Found \(name) at \(RSSI) dBm; connecting…")
        central.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(
        _ central: CBCentralManager,
        didFailToConnect peripheral: CBPeripheral,
        error: Error?
    ) {
        fail("Connection failed.")
    }

    func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        if error != nil { fail("The ring disconnected during transfer.") }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil,
              let service = peripheral.services?.first(where: { $0.uuid == serviceUUID }) else {
            fail("Classic O2Ring service not found.")
        }
        peripheral.discoverCharacteristics([notifyUUID, writeUUID], for: service)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard error == nil else { fail("Characteristic discovery failed.") }
        var notify: CBCharacteristic?
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == notifyUUID { notify = characteristic }
            if characteristic.uuid == writeUUID {
                writeCharacteristic = characteristic
                if characteristic.properties.contains(.write) {
                    writeType = .withResponse
                } else if characteristic.properties.contains(.writeWithoutResponse) {
                    writeType = .withoutResponse
                }
            }
        }
        guard let notify, writeCharacteristic != nil, writeType != nil else {
            fail("Required O2Ring characteristics not found.")
        }
        peripheral.setNotifyValue(true, for: notify)
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateNotificationStateFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, characteristic.isNotifying else {
            fail("Could not enable ring responses.")
        }
        var name = Data(sessionName.utf8)
        name.append(0)
        print("Opening stored session \(sessionName)…")
        send(command(0x03, payload: name), to: peripheral)
    }

    private func send(_ packet: Data, to peripheral: CBPeripheral) {
        guard let writeCharacteristic, let writeType else { return }
        let chunks = stride(from: 0, to: packet.count, by: 20).map {
            packet.subdata(in: $0..<min($0 + 20, packet.count))
        }
        for (index, chunk) in chunks.enumerated() {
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
        if let error { fail("Ring command failed: \(error.localizedDescription)") }
    }

    func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard error == nil, let value = characteristic.value else {
            fail("Could not read the ring response.")
        }
        response.append(value)
        processResponses(peripheral)
    }

    private func processResponses(_ peripheral: CBPeripheral) {
        while true {
            guard let header = response.firstIndex(of: 0x55) else {
                response.removeAll(keepingCapacity: true)
                return
            }
            if header > response.startIndex { response = Data(response[header...]) }
            guard response.count >= 8 else { return }
            let payloadLength = Int(response[5]) | (Int(response[6]) << 8)
            guard payloadLength <= 512 else {
                response = Data(response.dropFirst())
                continue
            }
            let totalLength = payloadLength + 8
            guard response.count >= totalLength else { return }
            let packet = Data(response.prefix(totalLength))
            response = Data(response.dropFirst(totalLength))
            guard packet[0] == 0x55, packet[2] == 0xff,
                  crc8(packet.dropLast()) == packet.last else { continue }
            handle(Data(packet.dropFirst(7).dropLast()), status: packet[1], peripheral: peripheral)
        }
    }

    private func handle(_ payload: Data, status: UInt8, peripheral: CBPeripheral) {
        guard status == 0 else { fail("Ring returned status \(status).") }
        switch state {
        case .opening:
            guard payload.count >= 2 else { fail("Missing file length.") }
            expectedSize = Int(payload[0]) | (Int(payload[1]) << 8)
            guard expectedSize > 0 else { fail("Stored session is empty.") }
            print("Downloading \(expectedSize) bytes…")
            state = .reading(0)
            send(command(0x04, block: 0), to: peripheral)
        case .reading(let block):
            contents.append(payload)
            if contents.count >= expectedSize {
                contents = contents.prefix(expectedSize)
                state = .closing
                send(command(0x05), to: peripheral)
            } else {
                let next = block + 1
                state = .reading(next)
                send(command(0x04, block: next), to: peripheral)
            }
        case .closing:
            saveAndFinish(peripheral)
        }
    }

    private func saveAndFinish(_ peripheral: CBPeripheral) {
        guard contents.count == expectedSize else { fail("Downloaded length mismatch.") }
        guard contents.count >= 26 else { fail("Downloaded file is too short.") }
        let version = Int(contents[0]) | (Int(contents[1]) << 8)
        guard version == 3 else { fail("Unexpected VLD version \(version).") }
        do {
            let files = FileManager.default
            let stagingDirectory = outputURL.deletingLastPathComponent()
                .appendingPathComponent(".o2ring-\(UUID().uuidString)", isDirectory: true)
            try files.createDirectory(
                at: stagingDirectory, withIntermediateDirectories: false,
                attributes: [.posixPermissions: 0o700]
            )
            defer { try? files.removeItem(at: stagingDirectory) }
            let stagingFile = stagingDirectory.appendingPathComponent("recording.vld")
            try contents.write(to: stagingFile)
            try files.setAttributes([.posixPermissions: 0o600], ofItemAtPath: stagingFile.path)
            // Publish the completed file without replacing an existing recording.
            try files.linkItem(at: stagingFile, to: outputURL)
        } catch {
            fail("Could not save the file: \(error.localizedDescription)")
        }
        print("Saved \(contents.count)-byte VLD3 recording to \(outputURL.path)")
        central.cancelPeripheralConnection(peripheral)
        exit(0)
    }

    private func fail(_ message: String) -> Never {
        if let peripheral { central?.cancelPeripheralConnection(peripheral) }
        FileHandle.standardError.write(Data("o2ring-download: \(message)\n".utf8))
        exit(1)
    }
}

private let downloader = O2RingDownload()
withExtendedLifetime(downloader) {
    RunLoop.main.run()
}
