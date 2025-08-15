import Foundation
import CallKit
import AVFoundation

class CallKitManager: NSObject {
    
    private let callController = CXCallController()
    private let provider: CXProvider
    internal var activeCalls: [UUID: Call] = [:]
    
    weak var voipManager: VoIPManager?
    
    struct Call {
        let uuid: UUID
        let handle: String
        var isOutgoing: Bool
        var isConnected: Bool = false
        var isMuted: Bool = false
        var isOnHold: Bool = false
        var pjsipCallId: Int?
    }
    
    override init() {
        let configuration = CXProviderConfiguration()
        configuration.localizedName = "VoIP App"
        configuration.maximumCallsPerCallGroup = 1
        configuration.maximumCallGroups = 1
        configuration.includesCallsInRecents = true
        configuration.supportsVideo = false
        configuration.supportedHandleTypes = [.phoneNumber, .generic]
        
        configuration.iconTemplateImageData = UIImage(systemName: "phone.fill")?.pngData()
        
        provider = CXProvider(configuration: configuration)
        
        super.init()
        
        provider.setDelegate(self, queue: nil)
    }
    
    func reportIncomingCall(callerName: String, callerId: String, completion: @escaping (Error?) -> Void) {
        let callUUID = UUID()
        let callHandle = CXHandle(type: .phoneNumber, value: callerId)
        
        let callUpdate = CXCallUpdate()
        callUpdate.remoteHandle = callHandle
        callUpdate.localizedCallerName = callerName
        callUpdate.hasVideo = false
        callUpdate.supportsHolding = true
        callUpdate.supportsGrouping = false
        callUpdate.supportsUngrouping = false
        callUpdate.supportsDTMF = true
        
        let call = Call(uuid: callUUID, handle: callerId, isOutgoing: false)
        activeCalls[callUUID] = call
        
        provider.reportNewIncomingCall(with: callUUID, update: callUpdate) { error in
            if let error = error {
                self.activeCalls.removeValue(forKey: callUUID)
                completion(error)
            } else {
                completion(nil)
            }
        }
    }
    
    func startOutgoingCall(to number: String) {
        let callUUID = UUID()
        let callHandle = CXHandle(type: .phoneNumber, value: number)
        
        let startCallAction = CXStartCallAction(call: callUUID, handle: callHandle)
        startCallAction.isVideo = false
        
        let transaction = CXTransaction(action: startCallAction)
        
        let call = Call(uuid: callUUID, handle: number, isOutgoing: true)
        activeCalls[callUUID] = call
        
        callController.request(transaction) { error in
            if let error = error {
                print("Error starting call: \(error)")
                self.activeCalls.removeValue(forKey: callUUID)
            }
        }
    }
    
    func endCall(uuid: UUID) {
        let endCallAction = CXEndCallAction(call: uuid)
        let transaction = CXTransaction(action: endCallAction)
        
        callController.request(transaction) { error in
            if let error = error {
                print("Error ending call: \(error)")
            }
        }
    }
    
    func setCallConnected(uuid: UUID) {
        activeCalls[uuid]?.isConnected = true
        provider.reportOutgoingCall(with: uuid, connectedAt: nil)
    }
    
    func updateCall(uuid: UUID, connectedAt: Date?) {
        if let connectedAt = connectedAt {
            provider.reportOutgoingCall(with: uuid, connectedAt: connectedAt)
        }
    }
    
    func muteCall(uuid: UUID, isMuted: Bool) {
        activeCalls[uuid]?.isMuted = isMuted
    }
    
    func holdCall(uuid: UUID, isOnHold: Bool) {
        activeCalls[uuid]?.isOnHold = isOnHold
    }
    
    func setPJSIPCallId(uuid: UUID, callId: Int) {
        activeCalls[uuid]?.pjsipCallId = callId
    }
    
    func getCallByUUID(_ uuid: UUID) -> Call? {
        return activeCalls[uuid]
    }
    
    func getCallByPJSIPId(_ callId: Int) -> (UUID, Call)? {
        for (uuid, call) in activeCalls {
            if call.pjsipCallId == callId {
                return (uuid, call)
            }
        }
        return nil
    }
}

extension CallKitManager: CXProviderDelegate {
    
    func providerDidReset(_ provider: CXProvider) {
        print("CallKit provider reset")
        activeCalls.removeAll()
        voipManager?.cleanup()
    }
    
    func provider(_ provider: CXProvider, perform action: CXStartCallAction) {
        let call = activeCalls[action.callUUID]
        
        do {
            let callId = try voipManager?.makeCall(to: call?.handle ?? "")
            if let callId = callId {
                setPJSIPCallId(uuid: action.callUUID, callId: callId)
            }
            action.fulfill()
        } catch {
            print("Failed to start call: \(error)")
            action.fail()
        }
    }
    
    func provider(_ provider: CXProvider, perform action: CXAnswerCallAction) {
        guard let call = activeCalls[action.callUUID],
              let pjsipCallId = call.pjsipCallId else {
            action.fail()
            return
        }
        
        voipManager?.answerCall(callId: pjsipCallId)
        activeCalls[action.callUUID]?.isConnected = true
        action.fulfill()
    }
    
    func provider(_ provider: CXProvider, perform action: CXEndCallAction) {
        guard let call = activeCalls[action.callUUID] else {
            action.fulfill()
            return
        }
        
        if let pjsipCallId = call.pjsipCallId {
            voipManager?.hangupCall(callId: pjsipCallId)
        }
        
        activeCalls.removeValue(forKey: action.callUUID)
        action.fulfill()
    }
    
    func provider(_ provider: CXProvider, perform action: CXSetMutedCallAction) {
        guard let call = activeCalls[action.callUUID] else {
            action.fail()
            return
        }
        
        voipManager?.setMicrophoneMute(action.isMuted)
        activeCalls[action.callUUID]?.isMuted = action.isMuted
        action.fulfill()
    }
    
    func provider(_ provider: CXProvider, perform action: CXSetHeldCallAction) {
        guard let call = activeCalls[action.callUUID],
              let pjsipCallId = call.pjsipCallId else {
            action.fail()
            return
        }
        
        if action.isOnHold {
            voipManager?.holdCall(callId: pjsipCallId)
        } else {
            voipManager?.unholdCall(callId: pjsipCallId)
        }
        
        activeCalls[action.callUUID]?.isOnHold = action.isOnHold
        action.fulfill()
    }
    
    func provider(_ provider: CXProvider, timedOutPerforming action: CXAction) {
        print("CallKit action timed out: \(action)")
        action.fail()
    }
    
    func provider(_ provider: CXProvider, didActivate audioSession: AVAudioSession) {
        print("CallKit audio session activated")
        voipManager?.configureAudioSession()
    }
    
    func provider(_ provider: CXProvider, didDeactivate audioSession: AVAudioSession) {
        print("CallKit audio session deactivated")
    }
}