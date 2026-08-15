import SwiftUI
import MessageUI

struct SMSComposerView: UIViewControllerRepresentable {
    @Environment(\.dismiss) var dismiss
    let recipients: [String]
    let body: String
    let completion: (MessageComposeResult) -> Void
    
    class Coordinator: NSObject, MFMessageComposeViewControllerDelegate {
        var parent: SMSComposerView
        
        init(_ parent: SMSComposerView) {
            self.parent = parent
        }
        
        func messageComposeViewController(_ controller: MFMessageComposeViewController, didFinishWith result: MessageComposeResult) {
            parent.completion(result)
            controller.dismiss(animated: true) {
                self.parent.dismiss()
            }
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    func makeUIViewController(context: Context) -> MFMessageComposeViewController {
        let controller = MFMessageComposeViewController()
        controller.messageComposeDelegate = context.coordinator
        controller.recipients = recipients
        controller.body = body
        return controller
    }
    
    func updateUIViewController(_ uiViewController: MFMessageComposeViewController, context: Context) {
        // No update needed
    }
    
    static var canSendText: Bool {
        MFMessageComposeViewController.canSendText()
    }
}
