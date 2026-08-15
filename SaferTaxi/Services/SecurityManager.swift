import Foundation
import LocalAuthentication

class SecurityManager {
    static let shared = SecurityManager()
    
    func canUseBiometrics() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error)
    }
    
    func canUseAuthentication() -> Bool {
        let context = LAContext()
        var error: NSError?
        return context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error)
    }
    
    func authenticateUser(reason: String, completion: @escaping (Bool, Error?) -> Void) {
        let context = LAContext()
        context.localizedCancelTitle = "Cancel"
        
        var biometricsError: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &biometricsError) {
            // First attempt native FaceID / TouchID
            context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, localizedReason: reason) { success, authError in
                if success {
                    DispatchQueue.main.async {
                        completion(true, nil)
                    }
                } else if let error = authError as? LAError, error.code == .userCancel {
                    // User explicitly cancelled
                    DispatchQueue.main.async {
                        completion(false, authError)
                    }
                } else {
                    // Fallback to device passcode
                    self.authenticateWithPasscode(reason: reason, completion: completion)
                }
            }
        } else {
            // Biometrics unavailable: direct passcode evaluation
            self.authenticateWithPasscode(reason: reason, completion: completion)
        }
    }
    
    private func authenticateWithPasscode(reason: String, completion: @escaping (Bool, Error?) -> Void) {
        let context = LAContext()
        var error: NSError?
        if context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) {
            context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason) { success, authError in
                DispatchQueue.main.async {
                    completion(success, authError)
                }
            }
        } else {
            // Device has no passcode set
            DispatchQueue.main.async {
                completion(true, nil)
            }
        }
    }
}
