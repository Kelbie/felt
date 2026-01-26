//
//  InlineScannerView.swift
//  felt
//

import SwiftUI
import AVFoundation
import UIKit

struct InlineScannerView: View {
    let onScan: (String) -> Void
    
    @State private var scannedCode: String = ""
    @State private var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @State private var sessionManager = InlineScannerSession()
    
    var body: some View {
        ZStack {
            if authorizationStatus == .authorized {
                // Camera preview
                CameraPreview(session: sessionManager.session, scannedCode: $scannedCode)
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
                }
            } else if authorizationStatus == .denied || authorizationStatus == .restricted {
                // Camera access denied
                VStack(spacing: 24) {
                    Image(systemName: "camera.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.secondary)
                    
                    Text("Camera Access Required")
                        .font(.title3)
                        .fontWeight(.semibold)
                    
                    Text("Enable camera access in Settings to scan QR codes")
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
                }
            } else {
                // Requesting permission
                VStack(spacing: 16) {
                    ProgressView()
                        .scaleEffect(1.2)
                    
                    Text("Requesting camera access...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear {
            let status = AVCaptureDevice.authorizationStatus(for: .video)
            if status == .authorized {
                sessionManager.configure(scannedCode: $scannedCode)
                sessionManager.start()
            }
            authorizationStatus = status
            if status == .notDetermined {
                Task {
                    await requestCameraPermission()
                }
            }
        }
        .onChange(of: authorizationStatus) { _, newValue in
            if newValue == .authorized {
                sessionManager.configure(scannedCode: $scannedCode)
                sessionManager.start()
            } else {
                sessionManager.stop()
            }
        }
        .onChange(of: scannedCode) { _, newValue in
            if !newValue.isEmpty {
                onScan(newValue)
                // Reset after scanning to allow scanning again
                scannedCode = ""
            }
        }
    }
    
    private func requestCameraPermission() async {
        let currentStatus = AVCaptureDevice.authorizationStatus(for: .video)
        
        await MainActor.run {
            authorizationStatus = currentStatus
        }
        
        if currentStatus == .notDetermined {
            await withTaskGroup(of: Bool.self) { group in
                group.addTask {
                    await AVCaptureDevice.requestAccess(for: .video)
                    return true
                }
                
                group.addTask {
                    try? await Task.sleep(nanoseconds: 10_000_000_000)
                    return false
                }
                
                _ = await group.next()
                group.cancelAll()
            }
            
            let updatedStatus = AVCaptureDevice.authorizationStatus(for: .video)
            
            await MainActor.run {
                authorizationStatus = updatedStatus
            }
            if updatedStatus == .authorized {
                sessionManager.configure(scannedCode: $scannedCode)
                sessionManager.start()
            }
        }
    }
}

final class InlineScannerSession: NSObject {
    let session = AVCaptureSession()
    private var isConfigured = false
    private var delegate: CaptureDelegate?

    func configure(scannedCode: Binding<String>) {
        guard !isConfigured else { return }

        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else {
            return
        }

        let videoInput: AVCaptureDeviceInput

        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            return
        }

        if session.canAddInput(videoInput) {
            session.addInput(videoInput)
        } else {
            return
        }

        let metadataOutput = AVCaptureMetadataOutput()

        if session.canAddOutput(metadataOutput) {
            session.addOutput(metadataOutput)
            delegate = CaptureDelegate(scannedCode: scannedCode)
            metadataOutput.setMetadataObjectsDelegate(delegate, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        }

        isConfigured = true
    }

    func start() {
        guard !session.isRunning else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
        }
    }

    func stop() {
        guard session.isRunning else { return }
        session.stopRunning()
    }
}
