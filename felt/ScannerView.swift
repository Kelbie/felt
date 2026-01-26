//
//  ScannerView.swift
//  felt
//

import SwiftUI
import Combine
import AVFoundation
import SwiftData

struct ScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    let onScan: ((String) -> Void)?
    
    @State private var scannedCode: String = ""
    @State private var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @State private var permissionError: String?
    @StateObject private var sessionManager = ScannerSessionManager()
    
    init(onScan: ((String) -> Void)? = nil) {
        self.onScan = onScan
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if authorizationStatus == .authorized {
                    // Camera preview
                    ScannerCameraPreview(sessionManager: sessionManager)
                        .ignoresSafeArea()
                        .onAppear {
                            sessionManager.startCamera()
                        }
                    
                    // Overlay with scanning frame
                    VStack {
                        Spacer()
                        
                        // Scanning frame indicator
                        RoundedRectangle(cornerRadius: 20)
                            .stroke(Color.white, lineWidth: 3)
                            .frame(width: 250, height: 250)
                            .overlay {
                                // Corner indicators
                                VStack {
                                    HStack {
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(width: 30, height: 3)
                                        Spacer()
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(width: 30, height: 3)
                                    }
                                    Spacer()
                                    HStack {
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(width: 30, height: 3)
                                        Spacer()
                                        Rectangle()
                                            .fill(Color.white)
                                            .frame(width: 30, height: 3)
                                    }
                                }
                                .padding(15)
                            }
                        
                        Spacer()
                        
                        Text("Position QR code within the frame")
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .padding()
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(.bottom, 40)
                    }
                } else if authorizationStatus == .denied || authorizationStatus == .restricted {
                    // Camera access denied
                    VStack(spacing: 32) {
                        Spacer()
                        
                        Image(systemName: "camera.fill")
                            .font(.system(size: 64))
                            .foregroundStyle(.secondary)
                        
                        Text("Camera Access Required")
                            .font(.title2)
                            .fontWeight(.semibold)
                        
                        Text("Please enable camera access in Settings to scan QR codes")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 40)
                        
                        Button("Open Settings") {
                            if let settingsUrl = URL(string: UIApplication.openSettingsURLString) {
                                UIApplication.shared.open(settingsUrl)
                            }
                        }
                        .foregroundStyle(.blue)
                        
                        Spacer()
                    }
                } else {
                    // Requesting permission or error state
                    VStack(spacing: 32) {
                        Spacer()
                        
                        if let error = permissionError {
                            Image(systemName: "exclamationmark.triangle")
                                .font(.system(size: 48))
                                .foregroundStyle(.orange)
                            
                            Text("Camera Access Issue")
                                .font(.title2)
                                .fontWeight(.semibold)
                            
                            Text(error)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                                .padding(.horizontal, 40)
                            
                            Button("Try Again") {
                                permissionError = nil
                                checkAndStartCamera()
                            }
                            .foregroundStyle(.blue)
                            .padding(.top, 16)
                        } else {
                            ProgressView()
                                .scaleEffect(1.5)
                            
                            Text("Requesting camera access...")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            
                            Button("Cancel") {
                                dismiss()
                            }
                            .foregroundStyle(.secondary)
                            .padding(.top, 16)
                        }
                        
                        Spacer()
                    }
                }
                
                // Manual paste option
                VStack {
                    Spacer()
                    
                    if #available(iOS 26, *) {
                        Button {
                            if let pasteString = UIPasteboard.general.string {
                                scannedCode = pasteString
                                handleScannedCode()
                            }
                        } label: {
                            Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                        .buttonStyle(.glass)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 16)
                    } else {
                        Button {
                            if let pasteString = UIPasteboard.general.string {
                                scannedCode = pasteString
                                handleScannedCode()
                            }
                        } label: {
                            Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 24)
                        .padding(.bottom, 16)
                    }
                }
            }
            .navigationTitle("Scan")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .onAppear {
                checkAndStartCamera()
            }
            .onDisappear {
                sessionManager.stop()
            }
            .onReceive(sessionManager.$lastScannedCode) { code in
                if !code.isEmpty && scannedCode != code {
                    scannedCode = code
                    handleScannedCode()
                }
            }
        }
    }
    
    private func checkAndStartCamera() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        authorizationStatus = status
        
        switch status {
        case .authorized:
            sessionManager.startCamera()
        case .notDetermined:
            Task {
                let granted = await AVCaptureDevice.requestAccess(for: .video)
                await MainActor.run {
                    authorizationStatus = granted ? .authorized : .denied
                    if granted {
                        sessionManager.startCamera()
                    }
                }
            }
        default:
            break
        }
    }

    private func handleScannedCode() {
        guard !scannedCode.isEmpty else { return }
        
        // Call the callback if provided
        onScan?(scannedCode)
        
        // Dismiss the scanner
        dismiss()
    }
}

// MARK: - Scanner Session Manager

final class ScannerSessionManager: NSObject, ObservableObject, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()
    @Published var lastScannedCode: String = ""
    
    private var isConfigured = false
    
    func startCamera() {
        if !isConfigured {
            configure()
        }
        
        guard isConfigured else { return }
        
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            if !self.session.isRunning {
                self.session.startRunning()
            }
        }
    }
    
    func stop() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
        }
    }
    
    private func configure() {
        guard !isConfigured else { return }
        
        session.beginConfiguration()
        
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            session.commitConfiguration()
            return
        }
        
        let videoInput: AVCaptureDeviceInput
        
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            session.commitConfiguration()
            return
        }
        
        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            session.commitConfiguration()
            return
        }
        
        let metadataOutput = AVCaptureMetadataOutput()
        
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        } else {
            session.commitConfiguration()
            return
        }
        
        session.commitConfiguration()
        isConfigured = true
    }
    
    // MARK: - AVCaptureMetadataOutputObjectsDelegate
    
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let metadataObject = metadataObjects.first,
              let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
              let stringValue = readableObject.stringValue else {
            return
        }
        
        // Only update if we have a new code
        if stringValue != lastScannedCode {
            lastScannedCode = stringValue
        }
    }
}

// MARK: - Scanner Camera Preview

struct ScannerCameraPreview: UIViewRepresentable {
    let sessionManager: ScannerSessionManager
    
    func makeUIView(context: Context) -> ScannerPreviewView {
        let view = ScannerPreviewView()
        view.session = sessionManager.session
        return view
    }
    
    func updateUIView(_ uiView: ScannerPreviewView, context: Context) {
        // Layout is handled by the view itself
    }
}

class ScannerPreviewView: UIView {
    var session: AVCaptureSession? {
        didSet {
            if let session = session {
                previewLayer.session = session
            }
        }
    }
    
    private let previewLayer = AVCaptureVideoPreviewLayer()
    
    override init(frame: CGRect) {
        super.init(frame: frame)
        setupPreviewLayer()
    }
    
    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setupPreviewLayer()
    }
    
    private func setupPreviewLayer() {
        previewLayer.videoGravity = .resizeAspectFill
        layer.addSublayer(previewLayer)
    }
    
    override func layoutSubviews() {
        super.layoutSubviews()
        previewLayer.frame = bounds
    }
}

#Preview {
    ScannerView()
        .environment(PreviewHelper.mockWalletManager)
}
