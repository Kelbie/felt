//
//  ReceiveView.swift
//  felt
//

import SwiftUI
import Combine
import CoreImage.CIFilterBuiltins
import CashuDevKit
import SwiftData

struct ReceiveView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    let amount: UInt64

    @State private var invoice: String?
    @State private var quoteId: String?
    @State private var isLoading = true
    @State private var errorMessage: String?
    @State private var isPaid = false
    @State private var checkingPayment = false
    @State private var paymentPollTask: Task<Void, Never>?

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                if isLoading {
                    ProgressView()
                        .scaleEffect(1.5)
                    Text("Creating invoice...")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else if let errorMessage {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 48))
                        .foregroundStyle(.orange)
                    Text(errorMessage)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal)
                } else if isPaid {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.green)
                    Text("Payment received!")
                        .font(.title2.bold())
                    HStack(spacing: 4) {
                        Text("₿")
                            .foregroundStyle(.secondary)
                        Text("\(amount)")
                            .foregroundStyle(.primary)
                    }
                    .font(.body)
                } else if let invoice {
                    // QR Code
                    if let qrImage = generateQRCode(from: invoice) {
                        Image(uiImage: qrImage)
                            .interpolation(.none)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 240, height: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 16))
                    }

                    // Invoice amount
                    HStack(spacing: 4) {
                        Text("₿")
                            .foregroundStyle(.secondary)
                        Text("\(amount)")
                            .foregroundStyle(.primary)
                    }
                    .font(.title2.bold())

                    // Copy button
                    if #available(iOS 26, *) {
                        Button {
                            UIPasteboard.general.string = invoice
                        } label: {
                            Label("Copy Invoice", systemImage: "doc.on.doc")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                        .buttonStyle(.glass)
                        .padding(.horizontal, 24)
                    } else {
                        Button {
                            UIPasteboard.general.string = invoice
                        } label: {
                            Label("Copy Invoice", systemImage: "doc.on.doc")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                                .background(.ultraThinMaterial, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .padding(.horizontal, 24)
                    }

                    // Check payment button
                    Button {
                        Task {
                            await checkPayment()
                        }
                    } label: {
                        if checkingPayment {
                            ProgressView()
                        } else {
                            Text("Check Payment")
                                .font(.subheadline)
                        }
                    }
                    .foregroundStyle(.secondary)
                    .disabled(checkingPayment)
                }

                Spacer()
            }
            .navigationTitle("Receive")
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
        .task {
            await createInvoice()
        }
        .onDisappear {
            stopPaymentPolling()
        }
    }

    private func createInvoice() async {
        do {
            let quote = try await wallet.createMintQuote(amount: amount)
            invoice = quote.request
            quoteId = quote.id
            isLoading = false
            startPaymentPolling()
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }

    private func checkPayment() async {
        guard let quoteId else { return }

        checkingPayment = true
        defer { checkingPayment = false }

        do {
            try await wallet.checkMintQuoteAndMint(quoteId: quoteId)
            isPaid = true
            stopPaymentPolling()
        } catch {
            // Payment not yet received or other error
            errorMessage = "Payment not received yet. Try again."
        }
    }

    private func startPaymentPolling() {
        stopPaymentPolling()
        guard quoteId != nil, !isPaid else { return }

        paymentPollTask = Task {
            while !Task.isCancelled {
                do {
                    try await Task.sleep(nanoseconds: 3_000_000_000)
                    guard !isPaid, let quoteId else { return }
                    try await wallet.checkMintQuoteAndMint(quoteId: quoteId)
                    await MainActor.run {
                        isPaid = true
                    }
                    return
                } catch {
                    continue
                }
            }
        }
    }

    private func stopPaymentPolling() {
        paymentPollTask?.cancel()
        paymentPollTask = nil
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()

        filter.message = Data(string.uppercased().utf8)
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }

        // Scale up the QR code
        let scale = 10.0
        let scaledImage = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }
}

#Preview {
    ReceiveView(amount: 1000)
        .environment(PreviewHelper.mockWalletManager)
}
