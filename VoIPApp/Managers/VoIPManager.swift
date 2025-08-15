import Foundation
import AVFoundation
import CallKit

protocol VoIPManagerDelegate: AnyObject {
    func onRegistrationChanged(isRegistered: Bool)
    func onCallStatusChanged(callId: Int, state: CallState)
    func onIncomingCall(callId: Int, callerInfo: String)
}

class VoIPManager: NSObject {
    
    weak var delegate: VoIPManagerDelegate?
    weak var callKitManager: CallKitManager?
    
    private let pjsipWrapper = PJSIPWrapper()
    private var isRegistered = false
    private var currentAccount: SIPAccount?
    private var pushToken: String?
    
    override init() {
        super.init()
        pjsipWrapper.delegate = self
    }
    
    func initializePJSIP() {
        do {
            try pjsipWrapper.initialize()
            print("PJSIP initialized successfully")
        } catch {
            print("Failed to initialize PJSIP: \(error)")
        }
    }
    
    func registerAccount(username: String, password: String, domain: String, proxy: String? = nil, port: Int = 5060, transport: SIPTransport = .udp, enableSRTP: Bool = true) {
        let account = SIPAccount(
            username: username,
            password: password,
            domain: domain,
            proxy: proxy,
            port: port,
            transport: transport,
            enableSRTP: enableSRTP
        )
        
        currentAccount = account
        
        do {
            try pjsipWrapper.registerAccount(account)
            print("Registration initiated for \(username)@\(domain)")
        } catch {
            print("Failed to register account: \(error)")
            delegate?.onRegistrationChanged(isRegistered: false)
        }
    }
    
    func unregister() {
        isRegistered = false
        currentAccount = nil
        delegate?.onRegistrationChanged(isRegistered: false)
    }
    
    func makeCall(to destination: String) throws -> Int {
        guard isRegistered else {
            throw PJSIPError.invalidConfiguration
        }
        
        let callId = try pjsipWrapper.makeCall(to: destination)
        return callId
    }
    
    func answerCall(callId: Int) {
        pjsipWrapper.answerCall(callId: callId)
    }
    
    func hangupCall(callId: Int) {
        pjsipWrapper.hangupCall(callId: callId)
    }
    
    func holdCall(callId: Int) {
        print("Hold call functionality would be implemented here")
    }
    
    func unholdCall(callId: Int) {
        print("Unhold call functionality would be implemented here")
    }
    
    func setMicrophoneMute(_ muted: Bool) {
        pjsipWrapper.setMicrophoneMute(muted)
    }
    
    func setSpeakerEnabled(_ enabled: Bool) {
        pjsipWrapper.setSpeakerEnabled(enabled)
    }
    
    func updatePushToken(_ token: String) {
        pushToken = token
        print("VoIP push token updated: \(token)")
    }
    
    func configureAudioSession() {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playAndRecord, mode: .voiceChat, options: [.allowBluetooth, .allowBluetoothA2DP])
            try audioSession.setActive(true)
            print("Audio session configured for VoIP call")
        } catch {
            print("Failed to configure audio session: \(error)")
        }
    }
    
    func cleanup() {
        pjsipWrapper.cleanup()
        isRegistered = false
        currentAccount = nil
    }
    
    func getRegistrationStatus() -> Bool {
        return isRegistered
    }
    
    func getCurrentAccount() -> SIPAccount? {
        return currentAccount
    }
}

extension VoIPManager: PJSIPWrapperDelegate {
    
    func onRegistrationState(isRegistered: Bool, statusCode: Int) {
        self.isRegistered = isRegistered
        
        DispatchQueue.main.async {
            self.delegate?.onRegistrationChanged(isRegistered: isRegistered)
            
            if isRegistered {
                print("Successfully registered with status code: \(statusCode)")
            } else {
                print("Registration failed or lost with status code: \(statusCode)")
            }
        }
    }
    
    func onIncomingCall(callId: Int, remoteInfo: String) {
        DispatchQueue.main.async {
            self.delegate?.onIncomingCall(callId: callId, callerInfo: remoteInfo)
            
            let callerName = self.extractCallerName(from: remoteInfo)
            let callerId = self.extractCallerId(from: remoteInfo)
            
            self.callKitManager?.reportIncomingCall(callerName: callerName, callerId: callerId) { error in
                if let error = error {
                    print("Failed to report incoming call to CallKit: \(error)")
                    self.hangupCall(callId: callId)
                } else {
                    // Find the most recent call without a PJSIP ID and assign it
                    if let callKitManager = self.callKitManager {
                        for (uuid, call) in callKitManager.activeCalls {
                            if call.pjsipCallId == nil {
                                callKitManager.setPJSIPCallId(uuid: uuid, callId: callId)
                                break
                            }
                        }
                    }
                }
            }
        }
    }
    
    func onCallState(callId: Int, state: CallState) {
        DispatchQueue.main.async {
            self.delegate?.onCallStatusChanged(callId: callId, state: state)
            
            if let (uuid, _) = self.callKitManager?.getCallByPJSIPId(callId) {
                switch state {
                case .confirmed:
                    self.callKitManager?.setCallConnected(uuid: uuid)
                case .disconnected:
                    self.callKitManager?.endCall(uuid: uuid)
                default:
                    break
                }
            }
        }
    }
    
    func onCallMediaState(callId: Int, hasMedia: Bool) {
        if hasMedia {
            configureAudioSession()
        }
    }
    
    private func extractCallerName(from remoteInfo: String) -> String {
        if let range = remoteInfo.range(of: "\"(.+?)\"", options: .regularExpression) {
            return String(remoteInfo[range].dropFirst().dropLast())
        }
        return extractCallerId(from: remoteInfo)
    }
    
    private func extractCallerId(from remoteInfo: String) -> String {
        if let range = remoteInfo.range(of: "sip:(.+?)@", options: .regularExpression) {
            let match = remoteInfo[range]
            let callerId = match.replacingOccurrences(of: "sip:", with: "").replacingOccurrences(of: "@", with: "")
            return callerId
        }
        return "Unknown"
    }
}