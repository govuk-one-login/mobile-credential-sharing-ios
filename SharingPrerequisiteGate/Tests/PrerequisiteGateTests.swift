import AVFoundation
import CoreBluetooth
import Foundation
import SharingBluetoothTransport
import SharingCameraService
@testable import SharingPrerequisiteGate
import Testing

@MainActor
@Suite("Prerequisite Gate Tests")
struct PrerequisiteGateTests {
    var sut = PrerequisiteGate()
    
    @Test("evaluatePrerequisites returns correct MissingPrerequisite for each CBManagerState")
    func evaluatePrerequisitesReturnCorrectState() throws {
        let mockBlePeripheralTransport = MockBlePeripheralTransport()
        sut.blePeripheralTransport = mockBlePeripheralTransport
        let prerequisite: [Prerequisite] = [.bluetooth]
        
        for state in [CBManagerState.poweredOn, .poweredOff, .resetting, .unknown, .unauthorized, .unsupported] {
            mockBlePeripheralTransport.mockPeripheralManagerState = state
            
            let result = sut.evaluatePrerequisites(for: prerequisite) {}
            
            switch state {
            case .poweredOn:
                #expect(result == [])
            case .unknown:
                #expect(result == [MissingPrerequisite.bluetooth(.stateUnknown)])
            case .resetting:
                #expect(result == [MissingPrerequisite.bluetooth(.stateResetting)])
            case .unsupported:
                #expect(result == [MissingPrerequisite.bluetooth(.stateUnsupported)])
            case .unauthorized:
                #expect(result == [MissingPrerequisite.bluetooth(.stateUnauthorized)])
            case .poweredOff:
                #expect(result == [MissingPrerequisite.bluetooth(.statePoweredOff)])
            @unknown default:
                fatalError("Should never be reached as all cases are covered")
            }
        }
    }
    
    @Test("evaluatePrerequisites returns correct MissingPrerequisite for each CBManagerAuthorization")
    mutating func evaluatePrerequisitesReturnCorrectAuth() throws {
        let mockBlePeripheralTransport = MockBlePeripheralTransport(mockPeripheralManagerState: .poweredOn)
        let prerequisite: [Prerequisite] = [.bluetooth]
        
        for auth in [CBManagerAuthorization.allowedAlways, .notDetermined, .denied, .restricted] {
            sut = PrerequisiteGate(cbManagerAuthorization: auth, requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>()
                .callAsFunction())
            sut.blePeripheralTransport = mockBlePeripheralTransport
            
            let result = sut.evaluatePrerequisites(for: prerequisite) {}
            
            switch auth {
            case .notDetermined:
                    #expect(result == [MissingPrerequisite.bluetooth(.authorizationNotDetermined)])
            case .restricted:
                    #expect(result == [MissingPrerequisite.bluetooth(.authorizationRestricted)])
            case .denied:
                    #expect(result == [MissingPrerequisite.bluetooth(.authorizationDenied)])
            case .allowedAlways:
                #expect(result == [])
            @unknown default:
                fatalError("Should never be reached as all cases are covered")
            }
        }
    }
    
    @Test("Ensures CBPeripheralManager is initialized when triggerResolution(for: MissingPrerequisite.bluetooth(.statePoweredOff))")
    mutating func showPowerAlertKeyIsTrue() throws {
        // Given
        MockCBPeripheralManager.initCalled = false
        #expect(MockCBPeripheralManager.initCalled == false)
        sut = PrerequisiteGate(
            cbManagerAuthorization: .allowedAlways,
            requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction()
        )
        let mockBlePeripheralTransport = MockBlePeripheralTransport()
        sut.blePeripheralTransport = mockBlePeripheralTransport
        
        // When
        sut.triggerResolution(for: MissingPrerequisite.bluetooth(.statePoweredOff))
        
        // Then
        #expect(MockCBPeripheralManager.initCalled == true)
        #expect(MockCBPeripheralManager.options as? [String: Bool] == [CBPeripheralManagerOptionShowPowerAlertKey: true])
    }
    
    @Test("evaluatePrerequisites initialises a BlePeripheralTransport if one does not exist")
    func initsPeripheralSession() {
        // Given
        #expect(sut.blePeripheralTransport == nil)

        // When
        _ = sut.evaluatePrerequisites(completion: {})
        
        // Then
        #expect(sut.blePeripheralTransport != nil)
    }
    
    @Test("triggerResolution(for: MissingPrerequisite.bluetooth(.authorizationNotDetermined)) initiates a BlePeripheralTransport")
    func triggerResolutionInitiatesCorrectly() {
        // Given
        #expect(sut.blePeripheralTransport == nil)
        
        // When
        sut.triggerResolution(for: MissingPrerequisite.bluetooth(.authorizationNotDetermined))
        
        // Then
        #expect(sut.blePeripheralTransport != nil)
    }
    
    @Test("triggerResolution(for: MissingPrerequisite.bluetooth(.authorizationNotDetermined)) assigns self as BlePeripheralTransport delegate")
    func triggerResolutionAssignsDelegate() {
        // Given
        #expect(sut.blePeripheralTransport?.delegate == nil)
        
        // When
        sut.triggerResolution(for: MissingPrerequisite.bluetooth(.authorizationNotDetermined))
        
        // Then
        #expect(sut.blePeripheralTransport?.delegate === sut.self)
    }
    

    @Test("bluetoothTransportDidPowerOn calls completion")
    func bluetoothTransportDidPowerOnCallsCompletion() async throws {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportDidPowerOn()
        
        // Then
        #expect(completionCalled == true)
    }
    
    @Test("bluetoothTransportDidFail calls completion")
    func bluetoothTransportDidFailCallsCompletion() async throws {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportDidFail(with: .unknown)
        
        // Then
        #expect(completionCalled == true)
    }
    
    @Test("bluetoothTransportDidStartAdvertising does not call completion")
    func didStartAdvertisingDoesNotCallCompletion() {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(for: [.bluetooth], completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportDidStartAdvertising()
        
        // Then
        #expect(completionCalled == false)
    }
    
    @Test("bluetoothTransportConnectionDidConnect does not call completion")
    func didConnectCentralDoesNotCallCompletion() {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(for: [.bluetooth], completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportConnectionDidConnect()
        
        // Then
        #expect(completionCalled == false)
    }
    
    @Test("bluetoothTransportDidReceiveMessageData does not call completion")
    func didReceiveMessageDataDoesNotCallCompletion() {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(for: [.bluetooth], completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportDidReceiveMessageData(Data())
        
        // Then
        #expect(completionCalled == false)
    }
    
    @Test("bluetoothTransportDidReceiveMessageEndRequest does not call completion")
    func didReceiveMessageEndRequestDoesNotCallCompletion() {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(for: [.bluetooth], completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportDidReceiveMessageEndRequest()
        
        // Then
        #expect(completionCalled == false)
    }
    
    @Test("blePeripheralTransportDidFinishSending does not call completion")
    func didFinishSendingDoesNotCallCompletion() {
        // Given
        var completionCalled = false
        let pendingBluetoothCompletion = {
            completionCalled = true
        }
        
        #expect(completionCalled == false)
        _ = sut.evaluatePrerequisites(for: [.bluetooth], completion: pendingBluetoothCompletion)
        
        // When
        sut.blePeripheralTransportDidFinishSending()
        
        // Then
        #expect(completionCalled == false)
    }
    
    // MARK: - Camera Evaluation Tests
    
    @Test("Unsupported camera hardware returns an unrecoverable missing prerequisite")
    func noCameraHardwareReturnsUnrecoverable() {
        // Given
        let mockCamera = MockCameraCapabilityProvider(isCameraAvailable: false)
        let sut = PrerequisiteGate(
            cbManagerAuthorization: .allowedAlways,
            requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction(),
            cameraHardware: mockCamera
        )
        
        // When
        let result = sut.evaluatePrerequisites(for: [.camera]) {}
        
        // Then
        #expect(result == [.camera(.stateUnsupported)])
        #expect(result.first?.isRecoverable == false)
    }
    
    @Test("Camera authorisation not determined returns a recoverable missing prerequisite")
    func cameraNotDeterminedReturnsRecoverable() {
        // Given
        let mockCamera = MockCameraCapabilityProvider(isCameraAvailable: true, authorizationStatus: .notDetermined)
        let sut = PrerequisiteGate(
            cbManagerAuthorization: .allowedAlways,
            requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction(),
            cameraHardware: mockCamera
        )
        
        // When
        let result = sut.evaluatePrerequisites(for: [.camera]) {}
        
        // Then
        #expect(result == [.camera(.authorizationNotDetermined)])
        #expect(result.first?.isRecoverable == true)
    }
    
    @Test("Camera authorisation denied returns an unrecoverable missing prerequisite")
    func cameraDeniedReturnsUnrecoverable() {
        // Given
        let mockCamera = MockCameraCapabilityProvider(isCameraAvailable: true, authorizationStatus: .denied)
        let sut = PrerequisiteGate(
            cbManagerAuthorization: .allowedAlways,
            requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction(),
            cameraHardware: mockCamera
        )
        
        // When
        let result = sut.evaluatePrerequisites(for: [.camera]) {}
        
        // Then
        #expect(result == [.camera(.authorizationDenied)])
        #expect(result.first?.isRecoverable == false)
    }
    
    @Test("Camera authorisation restricted returns an unrecoverable missing prerequisite")
    func cameraRestrictedReturnsUnrecoverable() {
        // Given
        let mockCamera = MockCameraCapabilityProvider(isCameraAvailable: true, authorizationStatus: .restricted)
        let sut = PrerequisiteGate(
            cbManagerAuthorization: .allowedAlways,
            requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction(),
            cameraHardware: mockCamera
        )
        
        // When
        let result = sut.evaluatePrerequisites(for: [.camera]) {}
        
        // Then
        #expect(result == [.camera(.authorizationRestricted)])
        #expect(result.first?.isRecoverable == false)
    }
    
    @Test("Camera authorisation granted returns no missing prerequisite")
    func cameraAuthorizedReturnsNoMissingPrerequisite() {
        // Given
        let mockCamera = MockCameraCapabilityProvider(isCameraAvailable: true, authorizationStatus: .authorized)
        let sut = PrerequisiteGate(
            cbManagerAuthorization: .allowedAlways,
            requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction(),
            cameraHardware: mockCamera
        )
        
        // When
        let result = sut.evaluatePrerequisites(for: [.camera]) {}
        
        // Then
        #expect(result.isEmpty)
    }
    
    @Test("triggerResolution for camera authorizationNotDetermined requests access and calls completion")
        func triggerResolutionForCameraRequestsAccessAndCallsCompletion() async {
            // Given
            let mockCamera = MockCameraCapabilityProvider(isCameraAvailable: true, authorizationStatus: .notDetermined)
            let sut = PrerequisiteGate(
                cbManagerAuthorization: .allowedAlways,
                requestBluetoothPowerOn: BluetoothPowerOnRequest<MockCBPeripheralManager>().callAsFunction(),
                cameraHardware: mockCamera
            )

            // When
            await withCheckedContinuation { continuation in
                _ = sut.evaluatePrerequisites(for: [.camera]) {
                    continuation.resume()
                }
                sut.triggerResolution(for: .camera(.authorizationNotDetermined))
            }

            // Then
            #expect(mockCamera.requestAccessCalled == true)
        }
}
