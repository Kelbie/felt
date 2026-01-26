//
//  LightningSendView.swift
//  felt
//

import SwiftUI
import SwiftData

struct LightningSendView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    let amount: UInt64

    @State private var invoice = ""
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
                    Text("Payment sent!")
                        .font(.title2.bold())
                } else {
                    // Amount display at top
                    VStack(spacing: 4) {
                        Text("\(amount) ₿")
                            .font(.system(size: 48, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.primary)

                        Text("Amount to send")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.top, 16)

                    Image(systemName: "bolt.fill")
                        .font(.system(size: 48))
                        .foregroundStyle(.yellow)

                    // Invoice input
                    TextField("Paste a Lightning invoice or Lightning address", text: $invoice, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(size: 17, design: .monospaced))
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

                    // Paste and Pay buttons - consistent sizing
                    VStack(spacing: 12) {
                        if #available(iOS 26, *) {
                            // Primary action button
                            Button {
                                Task { await payInvoice() }
                            } label: {
                                if isProcessing {
                                    ProgressView()
                                } else {
                                    Text("Pay")
                                }
                            }
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .buttonStyle(.glassProminent)
                            .disabled(invoice.isEmpty || isProcessing)
                            .opacity(invoice.isEmpty ? 0.5 : 1)
                            .padding(.horizontal, 24)

                            // Paste button - same size as primary
                            Button {
                                if let paste = UIPasteboard.general.string {
                                    invoice = paste
                                }
                            } label: {
                                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                                    .font(.headline)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 56)
                            }
                            .buttonStyle(.glass)
                            .padding(.horizontal, 24)
                        } else {
                            // Primary action button
                            Button {
                                Task { await payInvoice() }
                            } label: {
                                if isProcessing {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Text("Pay")
                                }
                            }
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(invoice.isEmpty ? AnyShapeStyle(.primary.opacity(0.3)) : AnyShapeStyle(.primary), in: Capsule())
                            .buttonStyle(.plain)
                            .disabled(invoice.isEmpty || isProcessing)
                            .padding(.horizontal, 24)

                            // Paste button - same size as primary
                            Button {
                                if let paste = UIPasteboard.general.string {
                                    invoice = paste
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
                        }
                    }
                    .padding(.bottom, 16)
                }

                if isSuccess {
                    Spacer()
                }
            }
            .navigationTitle("Pay Lightning")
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

    private func payInvoice() async {
        isProcessing = true
        errorMessage = nil
        defer { isProcessing = false }

        do {
            try await wallet.melt(invoice: invoice)
            isSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

#Preview {
    LightningSendView(amount: 1000)
        .environment(PreviewHelper.mockWalletManager)
}
