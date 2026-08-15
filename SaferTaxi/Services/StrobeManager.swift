import Foundation
import AVFoundation
import Observation

@Observable
class StrobeManager {
    static let shared = StrobeManager()
    
    private var strobeTimer: Timer?
    var isStrobeActive: Bool = false
    private var isTorchOn: Bool = false
    
    private init() {}
    
    func startStrobe() {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else {
            isStrobeActive = true
            return
        }
        
        stopStrobe()
        isStrobeActive = true
        
        // 5Hz strobe pulse (100ms interval)
        strobeTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            do {
                try device.lockForConfiguration()
                self.isTorchOn.toggle()
                device.torchMode = self.isTorchOn ? .on : .off
                device.unlockForConfiguration()
            } catch {
                // Ignore torch configuration lock failures
            }
        }
    }
    
    func stopStrobe() {
        strobeTimer?.invalidate()
        strobeTimer = nil
        isStrobeActive = false
        isTorchOn = false
        
        if let device = AVCaptureDevice.default(for: .video), device.hasTorch {
            do {
                try device.lockForConfiguration()
                device.torchMode = .off
                device.unlockForConfiguration()
            } catch {
                // Ignore torch shutdown errors
            }
        }
    }
    
    func toggleStrobe() {
        if isStrobeActive {
            stopStrobe()
        } else {
            startStrobe()
        }
    }
}
