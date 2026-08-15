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
        #if targetEnvironment(simulator)
        DispatchQueue.main.async {
            self.isCameraAvailable = false
        }
        #else
        let hasDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) != nil
        DispatchQueue.main.async {
            self.isCameraAvailable = hasDevice
        }
        #endif
    }
    
    func checkCameraPermission() {
        #if targetEnvironment(simulator)
        DispatchQueue.main.async {
            self.isCameraAuthorized = true
        }
        #else
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        DispatchQueue.main.async {
            self.isCameraAuthorized = (status == .authorized)
        }
        #endif
    }
    
    func setupCaptureSession() {
        #if targetEnvironment(simulator)
        return
        #else
        guard !isSessionConfigured, isCameraAvailable else { return }
        
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .high
        
        // Find best available back camera
        var backCamera: AVCaptureDevice?
        if let device = AVCaptureDevice.default(.builtInTripleCamera, for: .video, position: .back) {
            backCamera = device
        } else if let device = AVCaptureDevice.default(.builtInDualCamera, for: .video, position: .back) {
            backCamera = device
        } else if let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back) {
            backCamera = device
        }
        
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
        #endif
    }
    
    func startScanning() {
        #if targetEnvironment(simulator)
        DispatchQueue.main.async {
            self.isCameraAuthorized = true
            self.isCameraAvailable = false
            self.isScanning = true
        }
        #else
        guard isCameraAvailable else {
            DispatchQueue.main.async {
                self.isCameraAvailable = false
            }
            return
        }
        
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        
        switch status {
        case .authorized:
            DispatchQueue.main.async { self.isCameraAuthorized = true }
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
        #endif
    }
    
    func stopScanning() {
        #if targetEnvironment(simulator)
        DispatchQueue.main.async {
            self.isScanning = false
        }
        #else
        videoQueue.async { [weak self] in
            guard let self = self, self.captureSession.isRunning else { return }
            self.captureSession.stopRunning()
            DispatchQueue.main.async {
                self.isScanning = false
            }
        }
        #endif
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
                // Filter candidate bounding boxes by license plate aspect ratio (1.5 to 6.0)
                let width = obs.boundingBox.width
                let height = obs.boundingBox.height
                let ratio = height > 0 ? width / height : 0
                
                if ratio >= 1.5 && ratio <= 6.0 {
                    if let candidate = obs.topCandidates(1).first {
                        textLines.append(candidate.string)
                    }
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
