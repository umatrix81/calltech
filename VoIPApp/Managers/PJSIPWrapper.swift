import Foundation
import AVFoundation

enum PJSIPError: Error {
    case initializationFailed
    case registrationFailed
    case callFailed
    case invalidConfiguration
}

struct SIPAccount {
    let username: String
    let password: String
    let domain: String
    let proxy: String?
    let port: Int
    let transport: SIPTransport
    let enableSRTP: Bool
}

enum SIPTransport: String {
    case udp = "UDP"
    case tcp = "TCP"
    case tls = "TLS"
}

enum CallState {
    case idle
    case calling
    case incoming
    case connecting
    case confirmed
    case disconnected
}

protocol PJSIPWrapperDelegate: AnyObject {
    func onRegistrationState(isRegistered: Bool, statusCode: Int)
    func onIncomingCall(callId: Int, remoteInfo: String)
    func onCallState(callId: Int, state: CallState)
    func onCallMediaState(callId: Int, hasMedia: Bool)
}

class PJSIPWrapper {
    
    weak var delegate: PJSIPWrapperDelegate?
    private var isInitialized = false
    private var currentAccount: SIPAccount?
    private var activeCalls: [Int: CallState] = [:]
    
    init() {
    }
    
    func initialize() throws {
        guard !isInitialized else { return }
        
        let status = pjsua_create()
        guard status == 0 else {
            throw PJSIPError.initializationFailed
        }
        
        var cfg = pjsua_config()
        pjsua_config_default(&cfg)
        
        cfg.cb.on_reg_state = { acc_id in
            DispatchQueue.main.async {
                PJSIPWrapper.shared?.handleRegistrationState(accId: acc_id)
            }
        }
        
        cfg.cb.on_incoming_call = { acc_id, call_id, rdata in
            DispatchQueue.main.async {
                PJSIPWrapper.shared?.handleIncomingCall(callId: call_id)
            }
        }
        
        cfg.cb.on_call_state = { call_id, e in
            DispatchQueue.main.async {
                PJSIPWrapper.shared?.handleCallState(callId: call_id, event: e)
            }
        }
        
        cfg.cb.on_call_media_state = { call_id in
            DispatchQueue.main.async {
                PJSIPWrapper.shared?.handleCallMediaState(callId: call_id)
            }
        }
        
        var log_cfg = pjsua_logging_config()
        pjsua_logging_config_default(&log_cfg)
        log_cfg.level = 4
        log_cfg.console_level = 4
        
        var media_cfg = pjsua_media_config()
        pjsua_media_config_default(&media_cfg)
        media_cfg.clock_rate = 8000
        media_cfg.snd_clock_rate = 8000
        media_cfg.ec_tail_len = 0
        
        let initStatus = pjsua_init(&cfg, &log_cfg, &media_cfg)
        guard initStatus == 0 else {
            pjsua_destroy()
            throw PJSIPError.initializationFailed
        }
        
        configureTransports()
        
        let startStatus = pjsua_start()
        guard startStatus == 0 else {
            pjsua_destroy()
            throw PJSIPError.initializationFailed
        }
        
        isInitialized = true
        PJSIPWrapper.shared = self
    }
    
    private func configureTransports() {
        var udp_cfg = pjsua_transport_config()
        pjsua_transport_config_default(&udp_cfg)
        udp_cfg.port = 0
        
        var udp_id: pjsua_transport_id = 0
        pjsua_transport_create(PJSIP_TRANSPORT_UDP, &udp_cfg, &udp_id)
        
        var tcp_cfg = pjsua_transport_config()
        pjsua_transport_config_default(&tcp_cfg)
        tcp_cfg.port = 0
        
        var tcp_id: pjsua_transport_id = 0
        pjsua_transport_create(PJSIP_TRANSPORT_TCP, &tcp_cfg, &tcp_id)
        
        var tls_cfg = pjsua_transport_config()
        pjsua_transport_config_default(&tls_cfg)
        tls_cfg.port = 0
        
        var tls_id: pjsua_transport_id = 0
        pjsua_transport_create(PJSIP_TRANSPORT_TLS, &tls_cfg, &tls_id)
    }
    
    func registerAccount(_ account: SIPAccount) throws {
        guard isInitialized else {
            throw PJSIPError.initializationFailed
        }
        
        var acc_cfg = pjsua_acc_config()
        pjsua_acc_config_default(&acc_cfg)
        
        let sipUri = "sip:\(account.username)@\(account.domain)"
        let regUri = "sip:\(account.domain):\(account.port)"
        
        acc_cfg.id = pj_str(sipUri)
        acc_cfg.reg_uri = pj_str(regUri)
        acc_cfg.cred_count = 1
        acc_cfg.cred_info.0.realm = pj_str("*")
        acc_cfg.cred_info.0.scheme = pj_str("digest")
        acc_cfg.cred_info.0.username = pj_str(account.username)
        acc_cfg.cred_info.0.data = pj_str(account.password)
        
        if let proxy = account.proxy {
            acc_cfg.proxy_cnt = 1
            acc_cfg.proxy.0 = pj_str("sip:\(proxy):\(account.port);transport=\(account.transport.rawValue.lowercased())")
        }
        
        if account.enableSRTP {
            acc_cfg.use_srtp = PJMEDIA_SRTP_MANDATORY
            acc_cfg.srtp_secure_signaling = 1
        }
        
        var acc_id: pjsua_acc_id = 0
        let status = pjsua_acc_add(&acc_cfg, PJ_TRUE, &acc_id)
        guard status == 0 else {
            throw PJSIPError.registrationFailed
        }
        
        currentAccount = account
    }
    
    func makeCall(to destination: String) throws -> Int {
        guard isInitialized else {
            throw PJSIPError.initializationFailed
        }
        
        let uri = "sip:\(destination)@\(currentAccount?.domain ?? "")"
        var call_id: pjsua_call_id = PJSUA_INVALID_ID
        
        let status = pjsua_call_make_call(0, pj_str(uri), 0, nil, nil, &call_id)
        guard status == 0 else {
            throw PJSIPError.callFailed
        }
        
        activeCalls[Int(call_id)] = .calling
        return Int(call_id)
    }
    
    func answerCall(callId: Int) {
        pjsua_call_answer(pjsua_call_id(callId), 200, nil, nil)
        activeCalls[callId] = .confirmed
    }
    
    func hangupCall(callId: Int) {
        pjsua_call_hangup(pjsua_call_id(callId), 0, nil, nil)
        activeCalls.removeValue(forKey: callId)
    }
    
    func setMicrophoneMute(_ muted: Bool) {
        if muted {
            pjsua_conf_disconnect(0, 0)
        } else {
            pjsua_conf_connect(0, 0)
        }
    }
    
    func setSpeakerEnabled(_ enabled: Bool) {
        do {
            let audioSession = AVAudioSession.sharedInstance()
            if enabled {
                try audioSession.overrideOutputAudioPort(.speaker)
            } else {
                try audioSession.overrideOutputAudioPort(.none)
            }
        } catch {
            print("Failed to set speaker mode: \(error)")
        }
    }
    
    func cleanup() {
        if isInitialized {
            pjsua_destroy()
            isInitialized = false
        }
    }
    
    private static var shared: PJSIPWrapper?
    
    private func handleRegistrationState(accId: pjsua_acc_id) {
        var info = pjsua_acc_info()
        pjsua_acc_get_info(accId, &info)
        
        let isRegistered = info.status == 200
        delegate?.onRegistrationState(isRegistered: isRegistered, statusCode: Int(info.status))
    }
    
    private func handleIncomingCall(callId: pjsua_call_id) {
        var call_info = pjsua_call_info()
        pjsua_call_get_info(callId, &call_info)
        
        let remoteInfo = String(cString: call_info.remote_info.ptr)
        activeCalls[Int(callId)] = .incoming
        
        delegate?.onIncomingCall(callId: Int(callId), remoteInfo: remoteInfo)
    }
    
    private func handleCallState(callId: pjsua_call_id, event: UnsafePointer<pjsua_call_info>) {
        let state = event.pointee.state
        var callState: CallState = .idle
        
        switch state {
        case PJSIP_INV_STATE_CALLING:
            callState = .calling
        case PJSIP_INV_STATE_INCOMING:
            callState = .incoming
        case PJSIP_INV_STATE_CONNECTING:
            callState = .connecting
        case PJSIP_INV_STATE_CONFIRMED:
            callState = .confirmed
        case PJSIP_INV_STATE_DISCONNECTED:
            callState = .disconnected
            activeCalls.removeValue(forKey: Int(callId))
        default:
            callState = .idle
        }
        
        activeCalls[Int(callId)] = callState
        delegate?.onCallState(callId: Int(callId), state: callState)
    }
    
    private func handleCallMediaState(callId: pjsua_call_id) {
        var call_info = pjsua_call_info()
        pjsua_call_get_info(callId, &call_info)
        
        if call_info.media_status == PJSUA_CALL_MEDIA_ACTIVE {
            let conf_port = call_info.conf_slot
            pjsua_conf_connect(conf_port, 0)
            pjsua_conf_connect(0, conf_port)
            
            delegate?.onCallMediaState(callId: Int(callId), hasMedia: true)
        } else {
            delegate?.onCallMediaState(callId: Int(callId), hasMedia: false)
        }
    }
    
    deinit {
        cleanup()
    }
}

private func pj_str(_ string: String) -> pj_str_t {
    let cString = string.cString(using: .utf8)!
    return pj_str_t(ptr: UnsafeMutablePointer(mutating: cString), slen: pj_ssize_t(string.count))
}