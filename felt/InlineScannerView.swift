//
//  InlineScannerView.swift
//  felt
//

import SwiftUI
import AVFoundation
import UIKit
import Combine

struct InlineScannerView: View {
    let onScan: (String) -> Void

    @State private var scannedCode: String = ""
    @State private var authorizationStatus: AVAuthorizationStatus = .notDetermined
    @StateObject private var sessionManager = InlineScannerSession()

    var body: some View {
        ZStack {
            if authorizationStatus == .authorized {
                // Camera preview
                InlineCameraPreview(sessionManager: sessionManager)
                    .ignoresSafeArea()
                    .onAppear {
                        // Ensure camera is running when preview appears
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
            checkAndStartCamera()
        }
        .onDisappear {
            sessionManager.stop()
        }
        .onChange(of: scannedCode) { _, newValue in
            if !newValue.isEmpty {
                onScan(newValue)
                // Reset after scanning to allow scanning again
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    scannedCode = ""
                }
            }
        }
        .onReceive(sessionManager.$lastScannedCode) { code in
            if !code.isEmpty {
                scannedCode = code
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
}

final class InlineScannerSession: NSObject, ObservableObject, AVCaptureMetadataOutputObjectsDelegate {
    let session = AVCaptureSession()
    @Published var lastScannedCode: String = ""

    private var isConfigured = false
    private var isRunning = false

    func startCamera() {
        if !isConfigured {
            configure()
        }

        guard isConfigured else { return }

        // Always try to start the session if it's not running
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            if !self.session.isRunning {
                self.session.startRunning()
            }
            DispatchQueue.main.async {
                self.isRunning = self.session.isRunning
            }
        }
    }

    func stop() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            if self.session.isRunning {
                self.session.stopRunning()
            }
            DispatchQueue.main.async {
                self.isRunning = false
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

struct InlineCameraPreview: UIViewRepresentable {
    let sessionManager: InlineScannerSession

    func makeUIView(context: Context) -> CameraPreviewView {
        let view = CameraPreviewView()
        view.session = sessionManager.session
        return view
    }

    func updateUIView(_ uiView: CameraPreviewView, context: Context) {
        // Layout is handled by the view itself
    }
}

class CameraPreviewView: UIView {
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
