//
//  ScannerView.swift
//  felt
//

import SwiftUI
import AVFoundation
import SwiftData

struct ScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    let onScan: ((String) -> Void)?
    
    @State private var scannedCode: String = ""
    @State private var isAuthorized = false
    @State private var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @State private var isRequestingPermission = false
    @State private var permissionError: String?
    
    init(onScan: ((String) -> Void)? = nil) {
        self.onScan = onScan
    }

    var body: some View {
        NavigationStack {
            ZStack {
                if authorizationStatus == .authorized {
                    // Camera preview
                    CameraPreview(session: makeCaptureSession(), scannedCode: $scannedCode)
                        .ignoresSafeArea()
                    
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
                                Task {
                                    await requestCameraPermission()
                                }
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
                // Check current authorization status immediately
                authorizationStatus = AVCaptureDevice.authorizationStatus(for: .video)
            }
            .task {
                await requestCameraPermission()
            }
            .onChange(of: scannedCode) { _, newValue in
                if !newValue.isEmpty {
                    handleScannedCode()
                }
            }
        }
    }
    
    private func makeCaptureSession() -> AVCaptureSession {
        let session = AVCaptureSession()
        
        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            return session
        }
        
        let videoInput: AVCaptureDeviceInput
        
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            return session
        }
        
        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            return session
        }
        
        let metadataOutput = AVCaptureMetadataOutput()
        
        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            
            metadataOutput.setMetadataObjectsDelegate(CaptureDelegate(scannedCode: $scannedCode), queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        }
        
        return session
    }
    
    private func requestCameraPermission() async {
        // Prevent multiple simultaneous requests
        guard !isRequestingPermission else { return }
        
        await MainActor.run {
            isRequestingPermission = true
            permissionError = nil
        }
        
        // Check current status first
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .video)
        
        // Update state on main thread
        await MainActor.run {
            authorizationStatus = currentStatus
        }
        
        // If not determined, request permission with timeout
        if currentStatus == .notDetermined {
            // Request permission with timeout using TaskGroup
            await withTaskGroup(of: Bool.self) { group in
                // Add permission request
                group.addTask {
                    await AVCaptureDevice.requestAccess(for: .video)
                    return true
                }
                
                // Add timeout
                group.addTask {
                    try? await Task.sleep(nanoseconds: 10_000_000_000) // 10 seconds
                    return false
                }
                
                // Wait for first to complete, then cancel others
                _ = await group.next()
                group.cancelAll()
            }
            
            // Re-check status after request (more reliable than trusting the return value)
            let updatedStatus = AVCaptureDevice.authorizationStatus(for: .video)
            
            // Update state after permission request
            await MainActor.run {
                if updatedStatus == .notDetermined {
                    // Still not determined - likely system issue or user dismissed dialog
                    permissionError = "Camera permission request timed out or was cancelled. Please check Settings > Privacy & Security > Camera to enable access."
                    authorizationStatus = .denied
                } else {
                    authorizationStatus = updatedStatus
                    isAuthorized = updatedStatus == .authorized
                    if updatedStatus == .denied {
                        permissionError = nil // Clear error, show the denied UI instead
                    }
                }
                isRequestingPermission = false
            }
        } else {
            // Already determined, just update the state
            await MainActor.run {
                isAuthorized = currentStatus == .authorized
                isRequestingPermission = false
                permissionError = nil
            }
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

// Delegate to handle QR code detection
class CaptureDelegate: NSObject, AVCaptureMetadataOutputObjectsDelegate {
    @Binding var scannedCode: String
    
    init(scannedCode: Binding<String>) {
        _scannedCode = scannedCode
    }
    
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        if let metadataObject = metadataObjects.first,
           let readableObject = metadataObject as? AVMetadataMachineReadableCodeObject,
           let stringValue = readableObject.stringValue {
            scannedCode = stringValue
        }
    }
}

// Camera preview view
struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession
    @Binding var scannedCode: String
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView(frame: .zero)
        
        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.frame = view.bounds
        previewLayer.videoGravity = .resizeAspectFill
        view.layer.addSublayer(previewLayer)
        
        DispatchQueue.global(qos: .userInitiated).async {
            session.startRunning()
        }
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {
        if let previewLayer = uiView.layer.sublayers?.first as? AVCaptureVideoPreviewLayer {
            previewLayer.frame = uiView.bounds
        }
    }
}

#Preview {
    ScannerView()
        .environment(PreviewHelper.mockWalletManager)
}
