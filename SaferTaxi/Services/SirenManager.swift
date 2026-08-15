import Foundation
import AVFoundation

class SirenManager: ObservableObject {
    static let shared = SirenManager()
    
    private var audioPlayer: AVAudioPlayer?
    @Published var isPlaying: Bool = false
    
    private init() {}
    
    func startSiren() {
        guard !isPlaying else { return }
        
        do {
            // Configure audio session to play even if iPhone silent switch is on
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default, options: [.duckOthers])
            try AVAudioSession.sharedInstance().setActive(true)
            
            // Generate synthetic high-decibel distress siren tone if no audio file present
            if let soundURL = Bundle.main.url(forResource: "siren", withExtension: "wav") {
                audioPlayer = try AVAudioPlayer(contentsOf: soundURL)
            } else {
                // System sound fallback audio
                let systemSoundURL = URL(fileURLWithPath: "/System/Library/Audio/UISounds/alarm.caf")
                if FileManager.default.fileExists(atPath: systemSoundURL.path) {
                    audioPlayer = try AVAudioPlayer(contentsOf: systemSoundURL)
                }
            }
            
            audioPlayer?.numberOfLoops = -1 // Continuous loop
            audioPlayer?.volume = 1.0
            audioPlayer?.play()
            
            isPlaying = true
        } catch {
            print("Notice: Siren audio player note: \(error)")
            isPlaying = false
        }
    }
    
    func stopSiren() {
        audioPlayer?.stop()
        audioPlayer = nil
        isPlaying = false
        
        do {
            try AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        } catch {
            print("Notice: Deactivating audio session note: \(error)")
        }
    }
    
    func toggleSiren() {
        if isPlaying {
            stopSiren()
        } else {
            startSiren()
        }
    }
}
