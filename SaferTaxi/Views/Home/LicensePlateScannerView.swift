import SwiftUI
import AVFoundation

final class CameraPreviewUIView: UIView {
    override class var layerClass: AnyClass {
        AVCaptureVideoPreviewLayer.self
    }
    
    var previewLayer: AVCaptureVideoPreviewLayer {
        return layer as! AVCaptureVideoPreviewLayer
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer.frame = bounds
        if let connection = previewLayer.connection, connection.isVideoOrientationSupported {
            connection.videoOrientation = .portrait
        }
    }
}

struct LicensePlateCameraPreview: UIViewRepresentable {
    let captureSession: AVCaptureSession
    
    func makeUIView(context: Context) -> CameraPreviewUIView {
        let view = CameraPreviewUIView()
        view.backgroundColor = .black
        view.previewLayer.session = captureSession
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }
    
    func updateUIView(_ uiView: CameraPreviewUIView, context: Context) {
        if uiView.previewLayer.session !== captureSession {
            uiView.previewLayer.session = captureSession
        }
    }
}

/// Custom Apple-style viewfinder corner brackets
struct ViewfinderCornersShape: Shape {
    let cornerLength: CGFloat = 24
    
    func path(in rect: CGRect) -> Path {
        var path = Path()
        
        // Top-Left Corner
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + cornerLength))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX + cornerLength, y: rect.minY))
        
        // Top-Right Corner
        path.move(to: CGPoint(x: rect.maxX - cornerLength, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY + cornerLength))
        
        // Bottom-Right Corner
        path.move(to: CGPoint(x: rect.maxX, y: rect.maxY - cornerLength))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.maxX - cornerLength, y: rect.maxY))
        
        // Bottom-Left Corner
        path.move(to: CGPoint(x: rect.minX + cornerLength, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - cornerLength))
        
        return path
    }
}

struct LicensePlateScannerView: View {
    @Environment(\.dismiss) var dismiss
    @StateObject var scannerService = LicensePlateScannerService()
    
    @State private var expectedPlateInput: String = "7XYZ89"
    @State private var isPulseAnimating = false
    
    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            
            // Live Camera Viewfinder (Device) or Simulated Viewfinder (Simulator)
            if scannerService.isCameraAuthorized && scannerService.isCameraAvailable {
                LicensePlateCameraPreview(captureSession: scannerService.captureSession)
                    .ignoresSafeArea()
            } else {
                simulatedCameraBackground
            }
            
            // UI Viewfinder Overlay Deck
            VStack(spacing: 0) {
                // Floating Translucent Glass Top Header
                topGlassHeaderCard
                    .padding(.horizontal, 16)
                    .padding(.top, 12)
                
                Spacer()
                
                // Native Apple-Style Viewfinder Frame
                ZStack {
                    RoundedRectangle(cornerRadius: 16)
                        .fill(Color.black.opacity(0.25))
                        .frame(width: 300, height: 135)
                    
                    ViewfinderCornersShape()
                        .stroke(
                            statusAccentColor,
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round)
                        )
                        .frame(width: 300, height: 135)
                        .scaleEffect(isPulseAnimating ? 1.02 : 1.0)
                        .animation(.easeInOut(duration: 1.2).repeatForever(autoreverses: true), value: isPulseAnimating)
                    
                    VStack(spacing: 4) {
                        Image(systemName: "camera.viewfinder")
                            .font(.title2)
                            .foregroundStyle(statusAccentColor)
                        Text("Position license plate inside frame")
                            .font(.caption)
                            .fontWeight(.medium)
                            .foregroundStyle(.white.opacity(0.9))
                    }
                }
                .onAppear { isPulseAnimating = true }
                
                Spacer()
                
                // Floating Glass Status Card & Simulator Quick Actions
                VStack(spacing: 12) {
                    statusResultGlassCard
                    
                    if !scannerService.isCameraAvailable {
                        simulatorQuickActionsBar
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
        }
        .onAppear {
            scannerService.expectedPlate = expectedPlateInput
            scannerService.startScanning()
        }
        .onDisappear {
            scannerService.stopScanning()
        }
    }
    
    // MARK: - Top Glass Header Card
    
    private var topGlassHeaderCard: some View {
        VStack(spacing: 12) {
            HStack {
                HStack(spacing: 8) {
                    Image(systemName: "camera.viewfinder")
                        .font(.headline)
                        .foregroundStyle(.cyan)
                    Text("Verify Taxi Plate")
                        .font(.headline)
                        .fontWeight(.bold)
                        .foregroundStyle(.white)
                }
                
                Spacer()
                
                Button(action: { dismiss() }) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.7))
                }
            }
            
            // Expected Plate Input Field
            HStack(spacing: 10) {
                Image(systemName: "car.fill")
                    .foregroundStyle(.cyan)
                
                TextField("Expected Plate (e.g. 7XYZ89 or T1234)", text: $expectedPlateInput)
                    .font(.subheadline)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .foregroundStyle(.white)
                    .onChange(of: expectedPlateInput) { _, newValue in
                        let cleaned = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
                        scannerService.expectedPlate = cleaned.isEmpty ? nil : cleaned
                    }
                
                if !expectedPlateInput.isEmpty {
                    Button(action: {
                        expectedPlateInput = ""
                        scannerService.expectedPlate = nil
                    }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.white.opacity(0.5))
                    }
                }
            }
            .padding(10)
            .background(Color.black.opacity(0.4))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .padding(14)
        .appleUltraThinCard(cornerRadius: 18)
    }
    
    // MARK: - Floating Glass Status Card
    
    private var statusResultGlassCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(statusAccentColor.opacity(0.25))
                    .frame(width: 44, height: 44)
                
                Image(systemName: statusIconName)
                    .font(.title3)
                    .foregroundStyle(statusAccentColor)
            }
            
            VStack(alignment: .leading, spacing: 2) {
                Text(statusTitleText)
                    .font(.subheadline)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)
                Text(statusSubtitleText)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.85))
                    .lineLimit(2)
            }
            
            Spacer()
        }
        .padding(14)
        .appleUltraThinCard(cornerRadius: 16, strokeColor: statusAccentColor.opacity(0.5))
        .shadow(color: Color.black.opacity(0.3), radius: 12, x: 0, y: 6)
    }
    
    // MARK: - Simulator Quick Actions Bar
    
    private var simulatorQuickActionsBar: some View {
        VStack(spacing: 8) {
            HStack {
                Text("SIMULATOR MOCK SCAN")
                    .font(.caption2)
                    .fontWeight(.bold)
                    .foregroundStyle(.cyan)
                Spacer()
            }
            .padding(.horizontal, 4)
            
            HStack(spacing: 8) {
                Button("Match (\(expectedPlateInput.isEmpty ? "7XYZ89" : expectedPlateInput))") {
                    let target = expectedPlateInput.isEmpty ? "7XYZ89" : expectedPlateInput
                    simulatePlateScan(target)
                }
                .font(.caption2)
                .fontWeight(.bold)
                .buttonStyle(.borderedProminent)
                .tint(.green.opacity(0.7))
                
                Button("Mismatch (FAKE12)") {
                    simulatePlateScan("FAKE12")
                }
                .font(.caption2)
                .fontWeight(.bold)
                .buttonStyle(.borderedProminent)
                .tint(.red.opacity(0.7))
                
                Button("Taxi (T12345)") {
                    simulatePlateScan("T12345")
                }
                .font(.caption2)
                .fontWeight(.bold)
                .buttonStyle(.borderedProminent)
                .tint(.orange.opacity(0.7))
            }
        }
        .padding(12)
        .appleUltraThinCard(cornerRadius: 14, strokeColor: Color.white.opacity(0.15))
    }
    
    private func simulatePlateScan(_ plate: String) {
        let result = LicensePlateSchemaEngine.evaluate(candidates: [plate], expectedPlate: scannerService.expectedPlate)
        scannerService.scannedResult = result
        if case .exactMatch = result.status {
            UINotificationFeedbackGenerator().notificationOccurred(.success)
        } else if case .mismatch = result.status {
            UINotificationFeedbackGenerator().notificationOccurred(.error)
        }
    }
    
    // MARK: - Status Theme Helpers
    
    private var statusAccentColor: Color {
        switch scannerService.scannedResult.status {
        case .exactMatch:
            return Color.green
        case .mismatch:
            return Color.red
        case .commercialTaxiDetected:
            return Color.yellow
        case .noMatch:
            return Color.cyan
        }
    }
    
    private var statusIconName: String {
        switch scannerService.scannedResult.status {
        case .exactMatch:
            return "checkmark.shield.fill"
        case .mismatch:
            return "exclamationmark.triangle.fill"
        case .commercialTaxiDetected:
            return "shield.fill"
        case .noMatch:
            return "text.viewfinder"
        }
    }
    
    private var statusTitleText: String {
        switch scannerService.scannedResult.status {
        case .exactMatch:
            return "Taxi Verified"
        case .mismatch:
            return "Vehicle Unverified"
        case .commercialTaxiDetected:
            return "Commercial Taxi Detected"
        case .noMatch:
            return "Scanning License Plate..."
        }
    }
    
    private var statusSubtitleText: String {
        switch scannerService.scannedResult.status {
        case .exactMatch(let plate):
            return "License plate \(plate) matches your booking."
        case .mismatch(let scanned, let expected):
            return "Scanned plate \(scanned) does not match expected \(expected)."
        case .commercialTaxiDetected(let plate, let region):
            return "Plate \(plate) matches \(region) taxi syntax."
        case .noMatch:
            return scannerService.isCameraAvailable ? "Point camera towards the front or rear vehicle plate." : "Tap a simulation button below to test plate verification."
        }
    }
    
    private var simulatedCameraBackground: some View {
        ZStack {
            LinearGradient(
                colors: [Color(red: 0.08, green: 0.10, blue: 0.14), Color.black],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
            
            // Subtle Grid Mesh Pattern
            VStack {
                Circle()
                    .fill(Color.cyan.opacity(0.08))
                    .frame(width: 350, height: 350)
                    .blur(radius: 50)
            }
        }
    }
}
