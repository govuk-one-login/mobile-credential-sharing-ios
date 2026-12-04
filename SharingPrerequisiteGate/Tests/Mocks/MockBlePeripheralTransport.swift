import CoreBluetooth
import SharingBluetoothTransport
import SharingPrerequisiteGate

class MockBlePeripheralTransport: BlePeripheralTransportProtocol {
    weak var delegate: (any BlePeripheralTransportDelegate)?
    
    var mockPeripheralManagerState: CBManagerState
    init(mockPeripheralManagerState: CBManagerState = .poweredOn) {
        self.mockPeripheralManagerState = mockPeripheralManagerState
    }
    
    func peripheralManagerState() -> CBManagerState {
        return mockPeripheralManagerState
    }
    
    func startAdvertising() {}
    
    func endSession(andNotify: Bool) {}

    func send(_ data: Data) {}
}
