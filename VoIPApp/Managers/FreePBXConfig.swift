import Foundation

struct FreePBXConfiguration {
    let serverAddress: String
    let username: String
    let password: String
    let extension: String
    let port: Int
    let transport: SIPTransport
    let enableSRTP: Bool
    let enableSTUN: Bool
    let stunServer: String?
    
    init(serverAddress: String,
         username: String,
         password: String,
         extension: String,
         port: Int = 5060,
         transport: SIPTransport = .udp,
         enableSRTP: Bool = true,
         enableSTUN: Bool = false,
         stunServer: String? = nil) {
        self.serverAddress = serverAddress
        self.username = username
        self.password = password
        self.extension = extension
        self.port = port
        self.transport = transport
        self.enableSRTP = enableSRTP
        self.enableSTUN = enableSTUN
        self.stunServer = stunServer
    }
    
    func toSIPAccount() -> SIPAccount {
        return SIPAccount(
            username: username,
            password: password,
            domain: serverAddress,
            proxy: serverAddress,
            port: port,
            transport: transport,
            enableSRTP: enableSRTP
        )
    }
    
    static func defaultFreePBXConfig() -> FreePBXConfiguration {
        return FreePBXConfiguration(
            serverAddress: "your-freepbx-server.com",
            username: "1001",
            password: "your-password",
            extension: "1001",
            port: 5060,
            transport: .udp,
            enableSRTP: true,
            enableSTUN: false
        )
    }
}

class FreePBXManager {
    private let voipManager: VoIPManager
    private var currentConfig: FreePBXConfiguration?
    
    init(voipManager: VoIPManager) {
        self.voipManager = voipManager
    }
    
    func configure(with config: FreePBXConfiguration) {
        currentConfig = config
        
        let sipAccount = config.toSIPAccount()
        
        voipManager.registerAccount(
            username: sipAccount.username,
            password: sipAccount.password,
            domain: sipAccount.domain,
            proxy: sipAccount.proxy,
            port: sipAccount.port,
            transport: sipAccount.transport,
            enableSRTP: sipAccount.enableSRTP
        )
    }
    
    func makeCallToExtension(_ extension: String) throws -> Int {
        guard let config = currentConfig else {
            throw PJSIPError.invalidConfiguration
        }
        
        return try voipManager.makeCall(to: extension)
    }
    
    func makeCallToExternalNumber(_ number: String) throws -> Int {
        guard let config = currentConfig else {
            throw PJSIPError.invalidConfiguration
        }
        
        let dialString = "9\(number)"
        return try voipManager.makeCall(to: dialString)
    }
    
    func getCurrentConfig() -> FreePBXConfiguration? {
        return currentConfig
    }
    
    func validateConfiguration(_ config: FreePBXConfiguration) -> [String] {
        var errors: [String] = []
        
        if config.serverAddress.isEmpty {
            errors.append("Server address is required")
        }
        
        if config.username.isEmpty {
            errors.append("Username is required")
        }
        
        if config.password.isEmpty {
            errors.append("Password is required")
        }
        
        if config.extension.isEmpty {
            errors.append("Extension is required")
        }
        
        if config.port < 1 || config.port > 65535 {
            errors.append("Port must be between 1 and 65535")
        }
        
        if !isValidHostname(config.serverAddress) {
            errors.append("Invalid server address format")
        }
        
        return errors
    }
    
    private func isValidHostname(_ hostname: String) -> Bool {
        let hostnameRegex = "^[a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?([.][a-zA-Z0-9]([a-zA-Z0-9-]*[a-zA-Z0-9])?)*$"
        let ipRegex = "^((25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)\\.){3}(25[0-5]|2[0-4][0-9]|[01]?[0-9][0-9]?)$"
        
        let hostnamePredicate = NSPredicate(format: "SELF MATCHES %@", hostnameRegex)
        let ipPredicate = NSPredicate(format: "SELF MATCHES %@", ipRegex)
        
        return hostnamePredicate.evaluate(with: hostname) || ipPredicate.evaluate(with: hostname)
    }
}