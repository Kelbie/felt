//
//  EcashReceiveView.swift
//  felt
//

import SwiftUI
import SwiftData

struct EcashReceiveView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet

    @State private var tokenInput = ""
    @State private var isProcessing = false
    @State private var errorMessage: String?
    @State private var isSuccess = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                if isSuccess {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.green)
                    Text("Token received!")
                        .font(.title2)
                        .fontWeight(.semibold)
                } else {
                    Image(systemName: "dollarsign.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.secondary)

                    Text("Paste a Cashu token to receive")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    // Token input
                    TextField("cashuA...", text: $tokenInput, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(3...6)
                        .padding()
                        .background(.primary.opacity(0.05))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .padding(.horizontal, 24)

                    if let errorMessage {
                        Text(errorMessage)
                            .font(.caption)
                            .foregroundStyle(.red)
                    }

                    Spacer()

                    // Paste and Receive buttons
                    VStack(spacing: 12) {
                        if #available(iOS 26, *) {
                            Button {
                                if let paste = UIPasteboard.general.string {
                                    tokenInput = paste
                                }
                            } label: {
                                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 56)
                            }
                            .buttonStyle(.glass)
                            .padding(.horizontal, 24)

                            Button {
                                Task { await receiveToken() }
                            } label: {
                                if isProcessing {
                                    ProgressView()
                                } else {
                                    Text("Receive Token")
                                }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .buttonStyle(.glassProminent)
                            .disabled(tokenInput.isEmpty || isProcessing)
                            .opacity(tokenInput.isEmpty ? 0.5 : 1)
                            .padding(.horizontal, 24)
                        } else {
                            Button {
                                if let paste = UIPasteboard.general.string {
                                    tokenInput = paste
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

                            Button {
                                Task { await receiveToken() }
                            } label: {
                                if isProcessing {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text("Receive Token")
                                }
                            }
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(tokenInput.isEmpty ? AnyShapeStyle(.primary.opacity(0.3)) : AnyShapeStyle(.primary), in: Capsule())
                            .buttonStyle(.plain)
                            .disabled(tokenInput.isEmpty || isProcessing)
                            .padding(.horizontal, 24)
                        }
                    }
                    .padding(.bottom, 16)
                }

                if isSuccess {
                    Spacer()
                }
            }
            .navigationTitle("Receive Ecash")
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
        }
    }

    private func receiveToken() async {
        isProcessing = true
        errorMessage = nil
        defer { isProcessing = false }

        do {
            try await wallet.receiveToken(tokenInput)
            isSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    EcashReceiveView()
        .environment(PreviewHelper.mockWalletManager)
}
