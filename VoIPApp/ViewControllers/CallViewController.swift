import UIKit
import AVFoundation

class CallViewController: UIViewController {
    
    @IBOutlet weak var statusLabel: UILabel!
    @IBOutlet weak var serverTextField: UITextField!
    @IBOutlet weak var usernameTextField: UITextField!
    @IBOutlet weak var passwordTextField: UITextField!
    @IBOutlet weak var extensionTextField: UITextField!
    @IBOutlet weak var registerButton: UIButton!
    @IBOutlet weak var callTextField: UITextField!
    @IBOutlet weak var callButton: UIButton!
    @IBOutlet weak var hangupButton: UIButton!
    @IBOutlet weak var muteButton: UIButton!
    @IBOutlet weak var speakerButton: UIButton!
    @IBOutlet weak var registrationStatusLabel: UILabel!
    
    private var voipManager: VoIPManager!
    private var freePBXManager: FreePBXManager!
    private var currentCallId: Int?
    private var isMuted = false
    private var isSpeakerOn = false
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupVoIP()
        loadSavedConfiguration()
    }
    
    private func setupUI() {
        title = "VoIP Client"
        
        serverTextField.placeholder = "FreePBX Server (e.g., pbx.company.com)"
        usernameTextField.placeholder = "Username/Extension"
        passwordTextField.placeholder = "Password"
        passwordTextField.isSecureTextEntry = true
        extensionTextField.placeholder = "Extension to call"
        callTextField.placeholder = "Number to call"
        
        registerButton.setTitle("Register", for: .normal)
        callButton.setTitle("Call", for: .normal)
        hangupButton.setTitle("Hangup", for: .normal)
        muteButton.setTitle("Mute", for: .normal)
        speakerButton.setTitle("Speaker", for: .normal)
        
        statusLabel.text = "Ready"
        registrationStatusLabel.text = "Not Registered"
        
        hangupButton.isEnabled = false
        muteButton.isEnabled = false
        speakerButton.isEnabled = false
        callButton.isEnabled = false
        
        setupButtonStyles()
    }
    
    private func setupButtonStyles() {
        [registerButton, callButton, hangupButton, muteButton, speakerButton].forEach { button in
            button?.layer.cornerRadius = 8
            button?.backgroundColor = .systemBlue
            button?.setTitleColor(.white, for: .normal)
        }
        
        hangupButton.backgroundColor = .systemRed
        muteButton.backgroundColor = .systemOrange
        speakerButton.backgroundColor = .systemGreen
    }
    
    private func setupVoIP() {
        let appDelegate = UIApplication.shared.delegate as! AppDelegate
        voipManager = appDelegate.voipManager
        freePBXManager = FreePBXManager(voipManager: voipManager)
        
        voipManager.delegate = self
    }
    
    private func loadSavedConfiguration() {
        let defaults = UserDefaults.standard
        serverTextField.text = defaults.string(forKey: "server") ?? ""
        usernameTextField.text = defaults.string(forKey: "username") ?? ""
        passwordTextField.text = defaults.string(forKey: "password") ?? ""
        extensionTextField.text = defaults.string(forKey: "extension") ?? ""
    }
    
    private func saveConfiguration() {
        let defaults = UserDefaults.standard
        defaults.set(serverTextField.text, forKey: "server")
        defaults.set(usernameTextField.text, forKey: "username")
        defaults.set(passwordTextField.text, forKey: "password")
        defaults.set(extensionTextField.text, forKey: "extension")
    }
    
    @IBAction func registerButtonTapped(_ sender: UIButton) {
        guard let server = serverTextField.text, !server.isEmpty,
              let username = usernameTextField.text, !username.isEmpty,
              let password = passwordTextField.text, !password.isEmpty,
              let extension = extensionTextField.text, !extension.isEmpty else {
            showAlert(title: "Error", message: "Please fill in all fields")
            return
        }
        
        saveConfiguration()
        
        let config = FreePBXConfiguration(
            serverAddress: server,
            username: username,
            password: password,
            extension: extension,
            port: 5060,
            transport: .udp,
            enableSRTP: true
        )
        
        let errors = freePBXManager.validateConfiguration(config)
        if !errors.isEmpty {
            showAlert(title: "Configuration Error", message: errors.joined(separator: "\n"))
            return
        }
        
        statusLabel.text = "Registering..."
        registerButton.isEnabled = false
        
        freePBXManager.configure(with: config)
    }
    
    @IBAction func callButtonTapped(_ sender: UIButton) {
        guard let number = callTextField.text, !number.isEmpty else {
            showAlert(title: "Error", message: "Please enter a number to call")
            return
        }
        
        do {
            if number.allSatisfy({ $0.isNumber }) && number.count <= 4 {
                currentCallId = try freePBXManager.makeCallToExtension(number)
            } else {
                currentCallId = try freePBXManager.makeCallToExternalNumber(number)
            }
            
            statusLabel.text = "Calling \(number)..."
            callButton.isEnabled = false
            hangupButton.isEnabled = true
            muteButton.isEnabled = true
            speakerButton.isEnabled = true
            
        } catch {
            showAlert(title: "Call Failed", message: error.localizedDescription)
        }
    }
    
    @IBAction func hangupButtonTapped(_ sender: UIButton) {
        if let callId = currentCallId {
            voipManager.hangupCall(callId: callId)
            currentCallId = nil
        }
        
        resetCallUI()
    }
    
    @IBAction func muteButtonTapped(_ sender: UIButton) {
        isMuted.toggle()
        voipManager.setMicrophoneMute(isMuted)
        
        let title = isMuted ? "Unmute" : "Mute"
        muteButton.setTitle(title, for: .normal)
        muteButton.backgroundColor = isMuted ? .systemRed : .systemOrange
    }
    
    @IBAction func speakerButtonTapped(_ sender: UIButton) {
        isSpeakerOn.toggle()
        voipManager.setSpeakerEnabled(isSpeakerOn)
        
        let title = isSpeakerOn ? "Earpiece" : "Speaker"
        speakerButton.setTitle(title, for: .normal)
        speakerButton.backgroundColor = isSpeakerOn ? .systemRed : .systemGreen
    }
    
    private func resetCallUI() {
        statusLabel.text = "Ready"
        callButton.isEnabled = voipManager.getRegistrationStatus()
        hangupButton.isEnabled = false
        muteButton.isEnabled = false
        speakerButton.isEnabled = false
        
        isMuted = false
        isSpeakerOn = false
        muteButton.setTitle("Mute", for: .normal)
        speakerButton.setTitle("Speaker", for: .normal)
        muteButton.backgroundColor = .systemOrange
        speakerButton.backgroundColor = .systemGreen
    }
    
    private func showAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
    
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        view.endEditing(true)
    }
}

extension CallViewController: VoIPManagerDelegate {
    
    func onRegistrationChanged(isRegistered: Bool) {
        DispatchQueue.main.async {
            if isRegistered {
                self.registrationStatusLabel.text = "Registered"
                self.registrationStatusLabel.textColor = .systemGreen
                self.statusLabel.text = "Ready to make calls"
                self.callButton.isEnabled = true
                self.registerButton.setTitle("Unregister", for: .normal)
            } else {
                self.registrationStatusLabel.text = "Not Registered"
                self.registrationStatusLabel.textColor = .systemRed
                self.statusLabel.text = "Registration failed"
                self.callButton.isEnabled = false
                self.registerButton.setTitle("Register", for: .normal)
            }
            
            self.registerButton.isEnabled = true
        }
    }
    
    func onCallStatusChanged(callId: Int, state: CallState) {
        DispatchQueue.main.async {
            switch state {
            case .calling:
                self.statusLabel.text = "Calling..."
            case .incoming:
                self.statusLabel.text = "Incoming call..."
            case .connecting:
                self.statusLabel.text = "Connecting..."
            case .confirmed:
                self.statusLabel.text = "Call connected"
            case .disconnected:
                self.statusLabel.text = "Call ended"
                self.resetCallUI()
                self.currentCallId = nil
            case .idle:
                self.resetCallUI()
            }
        }
    }
    
    func onIncomingCall(callId: Int, callerInfo: String) {
        DispatchQueue.main.async {
            self.currentCallId = callId
            self.statusLabel.text = "Incoming call from \(callerInfo)"
            self.hangupButton.isEnabled = true
            self.muteButton.isEnabled = true
            self.speakerButton.isEnabled = true
        }
    }
}