import Foundation
import LocalAuthentication

/// Face ID, Touch ID or the phone's passcode in front of the journal.
enum JournalLock {
    /// True once the owner of the phone has confirmed it is them. A phone without a
    /// passcode has nothing to check, so it is let through rather than locked out.
    static func authenticate() async -> Bool {
        let context = LAContext()
        var problem: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &problem) else {
            return problem?.code == LAError.Code.passcodeNotSet.rawValue
        }
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthentication,
                                                    localizedReason: String(localized: "Unlock your journal"))
        } catch {
            return false
        }
    }
}
