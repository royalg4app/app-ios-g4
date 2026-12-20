import SwiftUI
import CoreBluetooth

final class BluetoothDiagnostics: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    @Published var status = "Bluetooth не активовано"
    @Published var devices: [CBPeripheral] = []
    @Published var battery: Int?
    @Published var services: [String] = []
    @Published var connectedID: UUID?
    private var central: CBCentralManager?
    private var peripheral: CBPeripheral?
    private var pendingScan = false
    func scan() {
        pendingScan = true
        if central == nil { central = CBCentralManager(delegate: self, queue: .main) }
        else if let central { centralManagerDidUpdateState(central) }
    }
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            if pendingScan { pendingScan = false; devices = []; status = "Пошук пристроїв…"; central.scanForPeripherals(withServices: nil) }
        case .poweredOff: status = "Увімкніть Bluetooth"
        case .unauthorized: status = "Немає дозволу Bluetooth"
        case .unsupported: status = "Bluetooth LE не підтримується"
        default: status = "Bluetooth недоступний"
        }
    }
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String: Any], rssi RSSI: NSNumber) {
        if !devices.contains(where: { $0.identifier == peripheral.identifier }) { devices.append(peripheral) }
    }
    func connect(_ device: CBPeripheral) {
        guard peripheral == nil else { return }
        central?.stopScan(); peripheral = device; battery = nil; services = []; status = "Підключення…"; central?.connect(device)
    }
    func disconnect() { if let peripheral { central?.cancelPeripheralConnection(peripheral) }; central?.stopScan(); pendingScan = false }
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        connectedID = peripheral.identifier; status = "Підключено"; peripheral.delegate = self; peripheral.discoverServices(nil)
    }
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) { clear(error?.localizedDescription ?? "Помилка підключення") }
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) { clear("Відключено") }
    private func clear(_ message: String) { peripheral = nil; connectedID = nil; battery = nil; services = []; status = message }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error { status = error.localizedDescription; return }
        services = (peripheral.services ?? []).map { $0.uuid.uuidString }
        for service in peripheral.services ?? [] where service.uuid == CBUUID(string: "180F") { peripheral.discoverCharacteristics([CBUUID(string: "2A19")], for: service) }
    }
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil else { return }
        for c in service.characteristics ?? [] where c.uuid == CBUUID(string: "2A19") && c.properties.contains(.read) { peripheral.readValue(for: c) }
    }
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, characteristic.uuid == CBUUID(string: "2A19"), let value = characteristic.value?.first, value <= 100 else { return }; battery = Int(value)
    }
}
struct BluetoothPanel: View {
    @ObservedObject var bluetooth: BluetoothDiagnostics
    var body: some View {
        Section("Bluetooth LE") {
            Text(bluetooth.status)
            Button("Пошук пристроїв") { bluetooth.scan() }.disabled(bluetooth.connectedID != nil)
            Button("Зупинити / відключити") { bluetooth.disconnect() }
            ForEach(bluetooth.devices, id: \.identifier) { device in
                Button(device.name ?? "Невідомий пристрій") { bluetooth.connect(device) }.disabled(bluetooth.connectedID != nil)
            }
            Text(bluetooth.battery.map { "Стандартний рівень батареї: \($0)%" } ?? "Рівень батареї: немає даних")
            ForEach(bluetooth.services, id: \.self) { service in Text(service).font(.caption) }
            Text("Підключайте лише власний пристрій. Протокол G4 не підтверджено; стандартний рівень батареї може не відповідати тяговій батареї.").font(.caption)
        }
    }
}
