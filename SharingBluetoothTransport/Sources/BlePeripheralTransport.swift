import CoreBluetooth
import Foundation
import SharingLogging

public protocol BlePeripheralTransportDelegate: AnyObject {
    func blePeripheralTransportDidPowerOn()
    func blePeripheralTransportDidStartAdvertising()
    func blePeripheralTransportConnectionDidConnect()
    func blePeripheralTransportDidReceiveMessageData(_ messageData: Data)
    func blePeripheralTransportDidReceiveMessageEndRequest()
    func blePeripheralTransportDidFinishSending()
    func blePeripheralTransportDidFail(with error: PeripheralError)
}

public protocol BlePeripheralTransportProtocol: AnyObject {
    var delegate: BlePeripheralTransportDelegate? { get set }
    func peripheralManagerState() -> CBManagerState
    func startAdvertising()
    func endSession(andNotify: Bool)
    func send(_ data: Data)
}

public final class BlePeripheralTransport: NSObject, BlePeripheralTransportProtocol {
    public static let defaultMaxReceiveBufferSize = 64 * 1024
    private static let maximumMdocUpdateValueLength = 512
    private static let firstByteHeaderCount = 1
    
    public weak var delegate: BlePeripheralTransportDelegate?

    private(set) var subscribedCentral: BluetoothCentralProtocol?
    private(set) var characteristicData: [CharacteristicType: Data] = [:]
    private(set) var serviceCBUUID: CBUUID

    private var peripheralManager: PeripheralManagerProtocol
    
    let maxReceiveBufferSize: Int
    
    private var connectionEstablished: Bool = false

    private var service: CBMutableService?
    
    var pendingData: Data?

    init(
        peripheralManager: PeripheralManagerProtocol,
        serviceUUID: UUID,
        maxReceiveBufferSize: Int = defaultMaxReceiveBufferSize
    ) {
        self.peripheralManager = peripheralManager
        self.serviceCBUUID = CBUUID(nsuuid: serviceUUID)
        self.maxReceiveBufferSize = maxReceiveBufferSize
        super.init()
        self.peripheralManager.delegate = self
    }

    public convenience init(
        serviceUUID: UUID,
        maxReceiveBufferSize: Int = defaultMaxReceiveBufferSize
    ) {
        self.init(
            peripheralManager: CBPeripheralManager(
                delegate: nil,
                queue: nil,
                options: [
                    CBPeripheralManagerOptionShowPowerAlertKey: false
                ]
            ),
            serviceUUID: serviceUUID,
            maxReceiveBufferSize: maxReceiveBufferSize
        )
    }

    deinit {
        self.tearDownService()
    }
}

public extension BlePeripheralTransport {
    func peripheralManagerState() -> CBManagerState {
        return peripheralManager.state
    }

    func startAdvertising() {
        let service = self.mutableServiceWithServiceCharacterics(self.serviceCBUUID)
        self.service = service
        peripheralManager.removeAllServices()
        peripheralManager.add(service)
        peripheralManager.startAdvertising(
            [CBAdvertisementDataServiceUUIDsKey: [service.uuid]]
        )
    }
    
    func send(_ data: Data) {
        guard connectionEstablished,
              let serverToClientChar = service?.characteristics?.first(where: {
                  $0.uuid == CharacteristicType.serverToClient.cbUUID
              }) as? CBMutableCharacteristic else {
            onError(.clientToServerError("Cannot send data: connection not established or characteristic unavailable."))
            return
        }
        
        guard let subscribedCentral = subscribedCentral else {
            onError(.centralSubscriptionError("subscribedCentral should not be nil"))
            return
        }
        
        // Get the Maximum Transmission Unit from the subscribed Central
        /// The `subscribedCentral.maximumUpdateValueLength` from CoreBluetooth already subtracts the 3 BLE overhead bytes.
        /// Returns a maximum of 512
        let maximumUpdateValueLength: Int = min(
            subscribedCentral.maximumUpdateValueLength,
            Self.maximumMdocUpdateValueLength
        ) - Self.firstByteHeaderCount // subtract 1 byte to allow for first byte value
        Logger.log("Calculated chunk size: \(maximumUpdateValueLength)")
        
        var dataToSend = data
        
        // While the data to send is greater than the maximum length, we must send only a prefix up to that number, appended with the `moreData` first byte
        while dataToSend.count > maximumUpdateValueLength {
            let payload = Data([MessageDataFirstByte.moreData.rawValue]) + dataToSend.prefix(maximumUpdateValueLength)
            let sent = peripheralManager.updateValue(
                payload,
                for: serverToClientChar,
                onSubscribedCentrals: [subscribedCentral]
            )
            if !sent {
                self.pendingData = dataToSend
                return
            }
            
            Logger.log("Payload of data with 0x01 header sent: \(payload)")
            
            // Subtract the sent data from our `dataToSend` object
            dataToSend = dataToSend.dropFirst(maximumUpdateValueLength)
        }
        
        // Once the `dataToSend` is less than or equal to the maximum length, we send the full remaining data, appended with the `endOfData` first byte
        let payload = Data([MessageDataFirstByte.endOfData.rawValue]) + dataToSend
        let sent = peripheralManager.updateValue(
            payload,
            for: serverToClientChar,
            onSubscribedCentrals: [subscribedCentral]
        )
        if !sent {
            self.pendingData = dataToSend
            return
        }
        
        Logger.log("Final payload of data with 0x00 header sent: \(payload)")
        delegate?.blePeripheralTransportDidFinishSending()
    }

    func tearDownService() {
        service = nil
        connectionEstablished = false
        peripheralManager.removeAllServices()
        peripheralManager.stopAdvertising()
    }

    func endSession(andNotify: Bool) {
        if connectionEstablished && andNotify,
           let stateChar = service?.characteristics?.first(where: {
               $0.uuid == CharacteristicType.state.cbUUID
           }) as? CBMutableCharacteristic {
            stateChar.value = ConnectionState.end.data
            guard let subscribedCentral = subscribedCentral else {
                onError(.centralSubscriptionError("subscribedCentral should not be nil"))
                return
            }
            let sent = peripheralManager.updateValue(
                ConnectionState.end.data,
                for: stateChar,
                onSubscribedCentrals: [subscribedCentral]
            )
            Logger.log("GATT Notified 'State' characteristic with End command")
            Logger.log("BLE session terminated successfully via GATT End command")
            if !sent {
                Logger.log("Failed to notify GATT end command", level: .error)
                onError(.failedToNotifyEnd)
            }
        }
        tearDownService()
    }

    internal func onError(_ error: PeripheralError) {
        delegate?.blePeripheralTransportDidFail(with: error)
        Logger.log(error.errorDescription ?? "Peripheral error", level: .error)
    }

    internal func mutableServiceWithServiceCharacterics(_ cbUUID: CBUUID) -> CBMutableService {
        let characteristics: [CBMutableCharacteristic] = CharacteristicType
            .allCases.compactMap(
                { CBMutableCharacteristic(characteristic: $0) }
            )

        let service = CBMutableService(type: cbUUID, primary: true)
        service.characteristics = characteristics
        service.includedServices = []

        return service
    }
}

extension BlePeripheralTransport {
    func handleDidUpdateState(for peripheral: any PeripheralManagerProtocol) {
        let authorization = peripheral.authorization
        switch authorization {
        case .allowedAlways:
            switch peripheral.state {
            case .poweredOn:
                delegate?.blePeripheralTransportDidPowerOn()
            case .unknown, .resetting, .unsupported, .unauthorized, .poweredOff:
                onError(.notPoweredOn(peripheral.state))
            @unknown default:
                onError(.unknown)
            }
        case .notDetermined, .restricted, .denied:
            onError(.permissionsNotGranted(authorization))
        @unknown default:
            onError(.unknown)
        }
    }

    func handleDidAddService(
        for peripheral: any PeripheralManagerProtocol,
        service: CBService,
        error: (any Error)?
    ) {
        if let error {
            let peripheralError = PeripheralError.addServiceError(error.localizedDescription)

            // Notify delegate of failure
            onError(peripheralError)
            return
        }
        Logger.log("PeripheralManager did add service: \(service.uuid), advertising: \(peripheral.isAdvertising)")
    }
    
    func handleDidStartAdvertising(
        for peripheral: any PeripheralManagerProtocol,
        error: (any Error)?
    ) {
        if let error {
            onError(.startAdvertisingError(error.localizedDescription))
        } else {
            Logger.log("Advertising started: \(peripheral.isAdvertising)")
            delegate?.blePeripheralTransportDidStartAdvertising()
        }
    }

    func handleDidSubscribe(
        for peripheral: any PeripheralManagerProtocol,
        central: any BluetoothCentralProtocol,
        to characteristic: CBCharacteristic
    ) {
        
        if subscribedCentral == nil {
            self.subscribedCentral = central
            // Stop advertising when first central claims the session
            peripheralManager.stopAdvertising()
        } else if subscribedCentral?.identifier != central.identifier {
            onError(.centralSubscriptionError("A different Central has already subscribed"))
            return
        }

        Logger.log("Central did subscribe to characteristic: \(characteristic.uuid), advertising: \(peripheral.isAdvertising)")
        // Check if both chars have been subscribed to before forwarding to delegate?
        delegate?.blePeripheralTransportConnectionDidConnect()
    }

    func handleDidReceiveWrite(
        for peripheral: any PeripheralManagerProtocol,
        with requests: [any ATTRequestProtocol]
    ) {
        guard let firstRequest = requests.first else {
            return
        }

        switch firstRequest.characteristic.uuid {
        case CharacteristicType.state.cbUUID:
            handleStateRequest(for: peripheral, with: firstRequest)
        case CharacteristicType.clientToServer.cbUUID:
            handleClientToServerRequest(from: firstRequest.value)
        default:
            return
        }
    }
    
    private func handleStateRequest(for peripheral: any PeripheralManagerProtocol, with request: any ATTRequestProtocol) {
        if request.value == ConnectionState.start.data {
            Logger.log("Start request received")
            peripheral.respond(to: request, withResult: .success)
            // connection started
            connectionEstablished = true
        } else if request.value == ConnectionState.end.data {
            Logger.log("GATT received write request 0x02 on State")
            peripheral.respond(to: request, withResult: .success)
            connectionEstablished = false
            delegate?.blePeripheralTransportDidReceiveMessageEndRequest()
        } else {
            peripheral
                .respond(to: request, withResult: .requestNotSupported)
        }
    }
    
    func handleDidUnsubscribe() {
        guard connectionEstablished else { return }
        delegate?.blePeripheralTransportDidFail(with: .connectionTerminated)
    }
    
    func handleManagerIsReady() {
        guard let pendingData = self.pendingData else { return }
        self.pendingData = nil
        send(pendingData)
    }
    
    private func handleClientToServerRequest(from data: Data?) {
        guard connectionEstablished else {
            onError(.clientToServerError("Connection not established."))
            return
        }
        
        guard let data else {
            onError(.clientToServerError("Invalid data received, data is nil."))
            return
        }
        
        let bytes = [UInt8](data)
        guard let firstByte = bytes.first else {
            onError(.clientToServerError("Invalid data received, empty byte array."))
            return
        }
        
        let previousMessages = characteristicData[.clientToServer] ?? Data()
        let newMessage = Data(bytes.dropFirst())
        
        switch firstByte {
        case MessageDataFirstByte.moreData.rawValue:
            let accumulated = previousMessages + newMessage
            if accumulated.count > maxReceiveBufferSize {
                characteristicData[.clientToServer] = nil
                onError(.exceededMaxBufferSize(currentSize: accumulated.count, maxSize: maxReceiveBufferSize))
                endSession(andNotify: true)
            } else {
                characteristicData[.clientToServer] = accumulated
                Logger.log(
                    "Partial message received (\(accumulated.count)/\(maxReceiveBufferSize) bytes), further messages expected."
                )
            }
        case MessageDataFirstByte.endOfData.rawValue:
            let fullMessage = previousMessages + newMessage
            
            if fullMessage.count > maxReceiveBufferSize {
                characteristicData[.clientToServer] = nil
                onError(.exceededMaxBufferSize(currentSize: fullMessage.count, maxSize: maxReceiveBufferSize))
                endSession(andNotify: true)
                return
            }
            
            characteristicData[.clientToServer] = nil
            // Note: fullMessage is credential exchange payload material and must not be logged.
            Logger.log(
                "Full message received (\(fullMessage.count)/\(maxReceiveBufferSize) bytes)"
            )
            delegate?.blePeripheralTransportDidReceiveMessageData(fullMessage)
        default:
            onError(
                .clientToServerError(
                    "Invalid data received, first byte was not 0x01 or 0x00."
                )
            )
            return
        }
    }
}

enum ConnectionState: UInt8 {
    case start = 0x01
    case end = 0x02

    var data: Data {
        Data([rawValue])
    }
}

enum MessageDataFirstByte: UInt8 {
    case moreData = 0x01
    case endOfData = 0x00
}
