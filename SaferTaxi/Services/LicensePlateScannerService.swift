import Foundation
import AVFoundation
import Vision
import UIKit

class LicensePlateScannerService: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    @Published var scannedResult: PlateMatchResult = PlateMatchResult(status: .noMatch, scannedText: "")
    @Published var isCameraAuthorized: Bool = false
    @Published var isCameraAvailable: Bool = false
    @Published var isScanning: Bool = false
    
    var expectedPlate: String?
    
    let captureSession = AVCaptureSession()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let videoQueue = DispatchQueue(label: "com.safertaxi.videoQueue")
    private var isSessionConfigured = false
    
    private var lastScanTime = Date()
    private let feedbackGenerator = UINotificationFeedbackGenerator()
    
    override init() {
        super.init()
        checkCameraAvailability()
        checkCameraPermission()
    }
    
    func checkCameraAvailability() {
        let hasDevice = (AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) ?? AVCaptureDevice.default(for: .video)) != nil
        DispatchQueue.main.async {
            self.isCameraAvailable = hasDevice
        }
    }
    
    func checkCameraPermission() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        DispatchQueue.main.async {
            self.isCameraAuthorized = (status == .authorized)
        }
    }
    
    func setupCaptureSession() {
        guard !isSessionConfigured else { return }
        
        captureSession.beginConfiguration()
        if captureSession.canSetSessionPreset(.high) {
            captureSession.sessionPreset = .high
        }
        
        // Find best available back camera
        let backCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) ?? AVCaptureDevice.default(for: .video)
        
        if let videoDevice = backCamera,
           let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
           captureSession.canAddInput(videoInput) {
            captureSession.addInput(videoInput)
        }
        
        videoOutput.setSampleBufferDelegate(self, queue: videoQueue)
        videoOutput.alwaysDiscardsLateVideoFrames = true
        if captureSession.canAddOutput(videoOutput) {
            captureSession.addOutput(videoOutput)
        }
        
        captureSession.commitConfiguration()
        isSessionConfigured = true
    }
    
    func startScanning() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        
        switch status {
        case .authorized:
            DispatchQueue.main.async {
                self.isCameraAuthorized = true
            }
            videoQueue.async { [weak self] in
                guard let self = self else { return }
                self.setupCaptureSession()
                if !self.captureSession.isRunning {
                    self.captureSession.startRunning()
                    DispatchQueue.main.async {
                        self.isScanning = true
                    }
                }
            }
            
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.isCameraAuthorized = granted
                    if granted {
                        self?.startScanning()
                    }
                }
            }
            
        case .denied, .restricted:
            DispatchQueue.main.async {
                self.isCameraAuthorized = false
                self.isScanning = false
            }
            
        @unknown default:
            break
        }
    }
    
    func stopScanning() {
        videoQueue.async { [weak self] in
            guard let self = self, self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
            DispatchQueue.main.async {
                self.isScanning = false
            }
        }
    }
    
    // MARK: - AVCaptureVideoDataOutputSampleBufferDelegate
    
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        // Throttle OCR processing to ~5 FPS to preserve battery and UI responsiveness
        guard Date().timeIntervalSince(lastScanTime) >= 0.2 else { return }
        lastScanTime = Date()
        
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        let request = VNRecognizeTextRequest { [weak self] request, error in
            guard let self = self, let observations = request.results as? [VNRecognizedTextObservation] else { return }
            
            var textLines: [String] = []
            for obs in observations {
                if let candidate = obs.topCandidates(1).first {
                    textLines.append(candidate.string)
                }
            }
            
            let candidates = LicensePlateSchemaEngine.extractCandidatePlates(from: textLines)
            let result = LicensePlateSchemaEngine.evaluate(candidates: candidates, expectedPlate: self.expectedPlate)
            
            DispatchQueue.main.async {
                self.scannedResult = result
                if case .exactMatch = result.status {
                    self.feedbackGenerator.notificationOccurred(.success)
                }
            }
        }
        
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = false
        
        let handler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, orientation: .right, options: [:])
        try? handler.perform([request])
    }
}
