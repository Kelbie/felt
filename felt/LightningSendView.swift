//
//  LightningSendView.swift
//  felt
//

import SwiftUI
import SwiftData
import UIKit

struct LightningSendView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    let amount: UInt64

    @State private var inputText = ""
    @State private var isProcessing = false
    @State private var errorMessage: String?
    @State private var isSuccess = false
    @State private var showScanner = false
    @FocusState private var isInputFocused: Bool
    
    // Detected input type
    private var inputType: InputType {
        let trimmed = inputText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty {
            return .empty
        } else if trimmed.contains("@") && trimmed.contains(".") {
            return .lightningAddress
        } else if trimmed.hasPrefix("lnbc") || trimmed.hasPrefix("lntb") || trimmed.hasPrefix("lnurl") {
            return .invoice
        } else {
            return .unknown
        }
    }
    
    private enum InputType {
        case empty, invoice, lightningAddress, unknown
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground)
                    .ignoresSafeArea()
                
                if isSuccess {
                    successView
                } else {
                    mainContentView
                }
            }
            .navigationTitle("Send")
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
            .sheet(isPresented: $showScanner) {
                ScannerView(onScan: { scannedCode in
                    inputText = scannedCode
                    showScanner = false
                })
            }
        }
    }
    
    // MARK: - Success View
    
    private var successView: some View {
        VStack(spacing: 32) {
            Spacer()
            
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            
            VStack(spacing: 8) {
                Text("Payment Sent!")
                    .font(.title2.bold())
                
                HStack(spacing: 0) {
                    Text("\(amount)")
                        .monospacedDigit()
                    Text(" ₿")
                }
                .font(.title3)
                .foregroundStyle(.secondary)
            }
            
            Spacer()
            
            Button {
                dismiss()
            } label: {
                Text("Done")
                    .font(.headline)
                    .foregroundStyle(.black)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(.white, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Main Content View
    
    private var mainContentView: some View {
        VStack(spacing: 0) {
            Spacer()
            
            // Amount display - matches ecash send screen position
            HStack(spacing: 0) {
                Text("₿")
                    .foregroundStyle(.secondary)
                Text("\(amount)")
                    .monospacedDigit()
            }
            .font(.system(size: 72, weight: .bold, design: .rounded))
            .padding(.bottom, 48)
            
            // Input section
            inputSection
            
            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
            }
            
            Spacer()
            
            // Bottom buttons
            bottomButtons
        }
    }
    
    // MARK: - Input Section
    
    private var inputSection: some View {
        VStack(spacing: 16) {
            // Input field with paste button
            HStack(spacing: 12) {
                HStack(spacing: 8) {
                    Text("To")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    
                    TextField("Invoice or Lightning Address", text: $inputText, axis: .vertical)
                        .textFieldStyle(.plain)
                        .font(.system(.body, design: .monospaced))
                        .lineLimit(1...3)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .focused($isInputFocused)
                }
                
                // Paste button
                Button {
                    if let paste = UIPasteboard.general.string {
                        inputText = paste
                    }
                } label: {
                    Text("Paste")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 8)
                        .background(.primary.opacity(0.15), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 24)
            
            // Show parsed invoice/address card if valid input
            if !inputText.isEmpty && inputType != .empty && inputType != .unknown {
                PaymentCard(text: inputText, showCopyButton: false)
                    .padding(.horizontal, 24)
            }
            
            // Scan QR Code option
            Button {
                showScanner = true
            } label: {
                HStack(spacing: 16) {
                    Image(systemName: "qrcode.viewfinder")
                        .font(.system(size: 24))
                        .foregroundStyle(.secondary)
                        .frame(width: 48, height: 48)
                        .background(.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
                    
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Scan QR Code")
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                        Text("Tap to scan an invoice")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 24)
            }
            .buttonStyle(.plain)
        }
    }
    
    // MARK: - Bottom Buttons
    
    private var bottomButtons: some View {
        VStack(spacing: 12) {
            // Pay button
            Button {
                Task { await processPayment() }
            } label: {
                if isProcessing {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("Pay")
                        .font(.headline)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .foregroundStyle(canPay ? .black : .secondary)
            .background(canPay ? Color.white : Color.white.opacity(0.3), in: Capsule())
            .buttonStyle(.plain)
            .disabled(!canPay || isProcessing)
            .padding(.horizontal, 24)
            
            // Paste from Clipboard button
            Button {
                if let paste = UIPasteboard.general.string {
                    inputText = paste
                }
            } label: {
                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
            }
            .buttonStyle(.plain)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Helpers
    
    private var canPay: Bool {
        !inputText.isEmpty && (inputType == .invoice || inputType == .lightningAddress)
    }

    private func processPayment() async {
        isProcessing = true
        errorMessage = nil
        defer { isProcessing = false }

        do {
            let paymentRequest: String
            
            if inputType == .lightningAddress {
                // Resolve lightning address to invoice
                paymentRequest = try await resolveLightningAddress(inputText, amount: amount)
            } else {
                paymentRequest = inputText
            }
            
            try await wallet.melt(invoice: paymentRequest)
            isSuccess = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }
    
    private func resolveLightningAddress(_ address: String, amount: UInt64) async throws -> String {
        // Parse lightning address (user@domain.com)
        let parts = address.split(separator: "@")
        guard parts.count == 2 else {
            throw LightningError.invalidAddress
        }
        
        let user = String(parts[0])
        let domain = String(parts[1])
        
        // Fetch LNURL-pay endpoint
        let wellKnownURL = URL(string: "https://\(domain)/.well-known/lnurlp/\(user)")!
        
        let (data, _) = try await URLSession.shared.data(from: wellKnownURL)
        let lnurlResponse = try JSONDecoder().decode(LNURLPayResponse.self, from: data)
        
        // Request invoice from callback
        let amountMsat = amount * 1000 // Convert sats to msats
        guard amountMsat >= lnurlResponse.minSendable && amountMsat <= lnurlResponse.maxSendable else {
            throw LightningError.amountOutOfRange
        }
        
        var callbackURL = URLComponents(string: lnurlResponse.callback)!
        callbackURL.queryItems = (callbackURL.queryItems ?? []) + [URLQueryItem(name: "amount", value: "\(amountMsat)")]
        
        let (invoiceData, _) = try await URLSession.shared.data(from: callbackURL.url!)
        let invoiceResponse = try JSONDecoder().decode(LNURLPayInvoiceResponse.self, from: invoiceData)
        
        return invoiceResponse.pr
    }
}

// MARK: - Lightning Address Support

enum LightningError: LocalizedError {
    case invalidAddress
    case amountOutOfRange
    case invalidResponse
    
    var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return "Invalid lightning address format"
        case .amountOutOfRange:
            return "Amount is outside the allowed range"
        case .invalidResponse:
            return "Invalid response from lightning address provider"
        }
    }
}

struct LNURLPayResponse: Codable {
    let callback: String
    let minSendable: UInt64
    let maxSendable: UInt64
    let metadata: String
    let tag: String
}

struct LNURLPayInvoiceResponse: Codable {
    let pr: String // payment request (invoice)
    let routes: [String]?
}

#Preview {
    LightningSendView(amount: 1000)
        .environment(PreviewHelper.mockWalletManager)
}
