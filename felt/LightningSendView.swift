//
//  LightningSendView.swift
//  felt
//

import SwiftUI
import SwiftData
import UIKit

struct LightningSendView: View {
    @Environment(WalletManager.self) private var wallet
    let amount: UInt64
    @Binding var navigationPath: NavigationPath

    @State private var inputText = ""
    @State private var isProcessing = false
    @State private var errorMessage: String?
    @State private var isSuccess = false
    @State private var showScanner = false
    @State private var showPasteSuccess = false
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
    
    private var canSend: Bool {
        inputType == .lightningAddress
    }

    var body: some View {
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
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    navigationPath.removeLast()
                } label: {
                    Image(systemName: "chevron.left")
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showScanner = true
                } label: {
                    Image(systemName: "qrcode.viewfinder")
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)
                }
            }
        }
        .sheet(isPresented: $showScanner) {
            ScannerView(onScan: { scannedCode in
                inputText = scannedCode
                showScanner = false
                validateAndNavigate()
            })
        }
        .onChange(of: inputText) { _, newValue in
            // Auto-navigate when invoice is detected
            if inputType == .invoice && !newValue.isEmpty {
                validateAndNavigate()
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
                    Text("₿")
                        .foregroundStyle(.secondary)
                    Text("\(amount)")
                        .monospacedDigit()
                }
                .font(.title3)
            }
            
            Spacer()
            
            Button {
                navigationPath.removeLast(navigationPath.count)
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
            
            // Send button (only for lightning addresses)
            sendButton
        }
    }
    
    // MARK: - Input Section
    
    private var inputSection: some View {
        VStack(spacing: 16) {
            // Input card with paste button (matching the copy button style from InvoiceCard)
            HStack(alignment: .center, spacing: 12) {
                // Text input
                TextField("Invoice or Lightning Address", text: $inputText, axis: .vertical)
                    .textFieldStyle(.plain)
                    .font(.system(size: 14, design: .monospaced))
                    .lineLimit(1...4)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($isInputFocused)
                    .frame(maxWidth: .infinity, alignment: .leading)
                
                // Paste button (same style as copy button in InvoiceCard)
                pasteButton
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal, 24)
            
            // Input type indicator
            if !inputText.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: inputTypeIcon)
                        .foregroundStyle(inputTypeColor)
                    Text(inputTypeLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 4)
            }
        }
    }
    
    // MARK: - Paste Button (matches copy button style)
    
    private var pasteButton: some View {
        Button {
            if let paste = UIPasteboard.general.string {
                inputText = paste.trimmingCharacters(in: .whitespacesAndNewlines)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    showPasteSuccess = true
                }
                
                Task {
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                        showPasteSuccess = false
                    }
                }
            }
        } label: {
            Image(systemName: showPasteSuccess ? "checkmark" : "doc.on.clipboard")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(showPasteSuccess ? .green : .secondary)
                .frame(width: 32, height: 32)
                .contentTransition(.symbolEffect(.replace))
                .scaleEffect(showPasteSuccess ? 1.1 : 1.0)
        }
        .buttonStyle(.plain)
        .background(.primary.opacity(0.08), in: Circle())
    }
    
    // MARK: - Send Button
    
    private var sendButton: some View {
        VStack(spacing: 12) {
            Button {
                Task { await processPayment() }
            } label: {
                if isProcessing {
                    ProgressView()
                        .tint(.black)
                } else {
                    Text("Send")
                        .font(.headline)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .foregroundStyle(canSend ? .black : .secondary)
            .background(canSend ? Color.white : Color.white.opacity(0.3), in: Capsule())
            .buttonStyle(.plain)
            .disabled(!canSend || isProcessing)
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
    }
    
    // MARK: - Input Type Helpers
    
    private var inputTypeIcon: String {
        switch inputType {
        case .empty:
            return "text.cursor"
        case .invoice:
            return "bolt.fill"
        case .lightningAddress:
            return "at"
        case .unknown:
            return "questionmark.circle"
        }
    }
    
    private var inputTypeColor: Color {
        switch inputType {
        case .empty, .unknown:
            return .secondary
        case .invoice:
            return .yellow
        case .lightningAddress:
            return .blue
        }
    }
    
    private var inputTypeLabel: String {
        switch inputType {
        case .empty:
            return "Enter an invoice or address"
        case .invoice:
            return "Lightning Invoice detected"
        case .lightningAddress:
            return "Lightning Address"
        case .unknown:
            return "Invalid format"
        }
    }
    
    // MARK: - Actions

    private func validateAndNavigate() {
        guard inputType == .invoice else { return }
        
        // For invoices, process payment immediately
        Task { await processPayment() }
    }

    private func processPayment() async {
        // Guard against reentry or invalid state
        guard !isProcessing else { return }
        guard !inputText.isEmpty else {
            errorMessage = "Please enter an invoice or lightning address"
            return
        }
        
        await MainActor.run {
            isProcessing = true
            errorMessage = nil
        }
        
        defer {
            Task { @MainActor in
                isProcessing = false
            }
        }

        do {
            let paymentRequest: String
            
            if inputType == .lightningAddress {
                // Resolve lightning address to invoice
                paymentRequest = try await resolveLightningAddress(inputText, amount: amount)
            } else {
                paymentRequest = inputText.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            
            try await wallet.melt(invoice: paymentRequest)
            
            await MainActor.run {
                isSuccess = true
            }
        } catch {
            await MainActor.run {
                errorMessage = error.localizedDescription
            }
        }
    }
    
    private func resolveLightningAddress(_ address: String, amount: UInt64) async throws -> String {
        // Parse lightning address (user@domain.com)
        let trimmedAddress = address.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let parts = trimmedAddress.split(separator: "@")
        guard parts.count == 2 else {
            throw LightningError.invalidAddress
        }
        
        let user = String(parts[0])
        let domain = String(parts[1])
        
        // Fetch LNURL-pay endpoint
        guard let wellKnownURL = URL(string: "https://\(domain)/.well-known/lnurlp/\(user)") else {
            throw LightningError.invalidAddress
        }
        
        let (data, response) = try await URLSession.shared.data(from: wellKnownURL)
        
        // Check HTTP response
        guard let httpResponse = response as? HTTPURLResponse, httpResponse.statusCode == 200 else {
            throw LightningError.invalidResponse
        }
        
        let lnurlResponse = try JSONDecoder().decode(LNURLPayResponse.self, from: data)
        
        // Request invoice from callback
        let amountMsat = amount * 1000 // Convert sats to msats
        guard amountMsat >= lnurlResponse.minSendable && amountMsat <= lnurlResponse.maxSendable else {
            throw LightningError.amountOutOfRange(min: lnurlResponse.minSendable, max: lnurlResponse.maxSendable)
        }
        
        guard var callbackURL = URLComponents(string: lnurlResponse.callback) else {
            throw LightningError.invalidResponse
        }
        callbackURL.queryItems = (callbackURL.queryItems ?? []) + [URLQueryItem(name: "amount", value: "\(amountMsat)")]
        
        guard let callbackRequestURL = callbackURL.url else {
            throw LightningError.invalidResponse
        }
        
        let (invoiceData, invoiceResponse) = try await URLSession.shared.data(from: callbackRequestURL)
        
        // Check HTTP response for invoice request
        guard let invoiceHttpResponse = invoiceResponse as? HTTPURLResponse, invoiceHttpResponse.statusCode == 200 else {
            throw LightningError.invalidResponse
        }
        
        let invoiceResult = try JSONDecoder().decode(LNURLPayInvoiceResponse.self, from: invoiceData)
        
        guard !invoiceResult.pr.isEmpty else {
            throw LightningError.invalidResponse
        }
        
        return invoiceResult.pr
    }
}

// MARK: - Lightning Address Support

enum LightningError: LocalizedError {
    case invalidAddress
    case amountOutOfRange(min: UInt64, max: UInt64)
    case invalidResponse
    case networkError(String)
    
    var errorDescription: String? {
        switch self {
        case .invalidAddress:
            return "Invalid lightning address format. Expected: user@domain.com"
        case .amountOutOfRange(let min, let max):
            let minSats = min / 1000
            let maxSats = max / 1000
            return "Amount must be between \(minSats) and \(maxSats) sats"
        case .invalidResponse:
            return "Invalid response from lightning address provider"
        case .networkError(let message):
            return "Network error: \(message)"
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
    NavigationStack {
        LightningSendView(amount: 1000, navigationPath: .constant(NavigationPath()))
            .environment(PreviewHelper.mockWalletManager)
    }
}
