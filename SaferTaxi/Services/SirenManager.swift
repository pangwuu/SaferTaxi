import Foundation
import AVFoundation
import AudioToolbox
import Observation

@Observable
class SirenManager {
    static let shared = SirenManager()
    
    private var audioPlayer: AVAudioPlayer?
    private var systemAlarmTimer: Timer?
    var isPlaying: Bool = false
    
    private init() {}
    
    func startSiren() {
        guard !isPlaying else { return }
        
        do {
            // Configure audio session to play even if iPhone silent switch is on
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            
            if let soundURL = Bundle.main.url(forResource: "siren", withExtension: "wav") {
                audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
                audioPlayer?.numberOfLoops = -1 // Continuous loop
                audioPlayer?.volume = 1.0
                audioPlayer?.play()
            } else {
                // High-visibility fallback using AudioServices alert sound
                AudioServicesPlayAlertSound(AppConstants.SoundIDs.alertSiren)
                systemAlarmTimer?.invalidate()
                systemAlarmTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { _ in
                    AudioServicesPlayAlertSound(AppConstants.SoundIDs.alertSiren)
                }
            }
            
            isPlaying = true
        } catch {
            // Fallback to system alert sound on error
            AudioServicesPlayAlertSound(AppConstants.SoundIDs.alertSiren)
            isPlaying = true
        }
    }
    
    func stopSiren() {
        audioPlayer?.stop()
        audioPlayer = nil
        systemAlarmTimer?.invalidate()
        systemAlarmTimer = nil
        isPlaying = false
        
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
    
    func toggleSiren() {
        if isPlaying {
            stopSiren()
        } else {
            startSiren()
        }
    }
}
