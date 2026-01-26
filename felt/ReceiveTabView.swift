//
//  ReceiveTabView.swift
//  felt
//

import SwiftUI
import CoreImage.CIFilterBuiltins
import CashuDevKit
import SwiftData

enum ReceiveMethod: String, CaseIterable, Hashable {
    case lightning
    case ecash
}

struct ReceiveTabView: View {

    @Environment(WalletManager.self) private var wallet
    @State private var showMintSetup = false
    @State private var receiveMethod: ReceiveMethod? = .ecash
    @State private var detectedToken: TokenDetails?
    @State private var isDecodingToken = false

    // Lightning invoice state
    @State private var amount = ""
    @State private var invoice: String?
    @State private var quoteId: String?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var isPaid = false
    @State private var checkingPayment = false
    @State private var invoiceAmount: UInt64 = 0
    @State private var paymentPollTask: Task<Void, Never>?

    // Ecash receive state
    @State private var tokenSuccess = false

    var body: some View {
        ZStack {
            if wallet.hasMint {
                // Main content based on receive method
                if receiveMethod == .lightning {
                    lightningReceiveView
                } else {
                    ecashReceiveView
                }

                // Title at top center
                VStack {
                    Text("Receive")
                        .font(.title2.bold())
                        .padding(.top, 8)
                    Spacer()
                }

                if receiveMethod == .lightning, invoice != nil || isPaid {
                    VStack {
                        HStack {
                            Button {
                                resetLightningState()
                                stopPaymentPolling()
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.title2)
                                    .fontWeight(.medium)
                                    .foregroundStyle(.primary)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            Spacer()
                        }
                        Spacer()
                    }
                    .padding(.top, 8)
                    .padding(.leading, 16)
                }

                // Toolbar with selection - top right (hidden when showing invoice)
                if invoice == nil && !isPaid {
                    VStack {
                        HStack {
                            Spacer()
                            ToolbarButtonGroup(
                                buttons: [
                                    ToolbarButton(id: "ecash", icon: "dollarsign.circle") {
                                        // Selection handled by binding
                                    },
                                    ToolbarButton(id: "lightning", icon: "bolt.fill") {
                                        // Selection handled by binding
                                    }
                                ],
                                selection: $receiveMethod,
                                selectionMap: [
                                    "ecash": .ecash,
                                    "lightning": .lightning
                                ]
                            )
                        }
                        Spacer()
                    }
                    .padding(.top, 8)
                    .padding(.trailing, 16)
                }
            } else {
                // Empty state when no mint connected
                emptyStateView
            }
        }
        .sheet(isPresented: $showMintSetup) {
            MintSetupView()
        }
        .sheet(item: $detectedToken) { tokenDetails in
            TokenDetailsView(tokenDetails: tokenDetails) {
                // On confirm - token was claimed
                detectedToken = nil
                tokenSuccess = true
                // Reset after a moment
                Task {
                    try? await Task.sleep(nanoseconds: 2_000_000_000)
                    await MainActor.run {
                        tokenSuccess = false
                    }
                }
            } onCancel: {
                detectedToken = nil
            }
        }
        .onChange(of: receiveMethod) { _, newValue in
            if newValue == .lightning {
                // Reset state when switching to lightning
                resetLightningState()
            }
            // Clear any detected token when switching methods
            detectedToken = nil
        }
    }

    private var displayAmount: String {
        amount.isEmpty ? "0" : amount
    }

    private var amountValue: UInt64 {
        UInt64(amount) ?? 0
    }

    // MARK: - Lightning Receive View

    @ViewBuilder
    private var lightningReceiveView: some View {
        let isAmountEntry = !isLoading && errorMessage == nil && !isPaid && invoice == nil

        ZStack {
            VStack(spacing: 0) {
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
                        .padding(.horizontal, 40)

                    Button("Try Again") {
                        self.errorMessage = nil
                    }
                    .font(.subheadline)
                    .foregroundStyle(.blue)
                } else if isPaid {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.green)
                    Text("Payment received!")
                        .font(.title2.bold())
                    if invoiceAmount > 0 {
                        HStack(spacing: 4) {
                            Text("₿")
                                .foregroundStyle(.secondary)
                            Text("\(invoiceAmount)")
                                .foregroundStyle(.primary)
                        }
                        .font(.body)
                    }

                    Button("Create New Invoice") {
                        resetLightningState()
                    }
                    .font(.subheadline)
                    .foregroundStyle(.blue)
                    .padding(.top, 16)
                } else if let invoice {
                    // Invoice QR display
                    VStack(spacing: 16) {
                        Spacer()
                        
                        // Amount - large and prominent, above QR
                        if invoiceAmount > 0 {
                            HStack(spacing: 8) {
                                Text("\(invoiceAmount)")
                                    .font(.system(size: 56, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                                Text("₿")
                                    .font(.title)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        
                        // QR Code - centered focal point
                        if let qrImage = generateQRCode(from: invoice) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 260, maxHeight: 260)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                                )
                        }
                        
                        // Subtle payment status indicator
                        HStack(spacing: 8) {
                            ProgressView()
                                .scaleEffect(0.8)
                                .tint(.secondary)
                            Text("Waiting for payment...")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                        .padding(.top, 8)
                        
                        Spacer()
                        
                        // Icon-only action buttons - circular, Liquid Glass
                        HStack(spacing: 24) {
                            if #available(iOS 26, *) {
                                Button {
                                    shareInvoice(invoice)
                                } label: {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 18, weight: .medium))
                                        .frame(width: 50, height: 50)
                                }
                                .buttonStyle(.glass)
                                .buttonBorderShape(.circle)
                                
                                Button {
                                    UIPasteboard.general.string = invoice
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 18, weight: .medium))
                                        .frame(width: 50, height: 50)
                                }
                                .buttonStyle(.glass)
                                .buttonBorderShape(.circle)
                            } else {
                                Button {
                                    shareInvoice(invoice)
                                } label: {
                                    Image(systemName: "square.and.arrow.up")
                                        .font(.system(size: 18, weight: .medium))
                                        .frame(width: 50, height: 50)
                                        .background(.ultraThinMaterial, in: Circle())
                                }
                                .buttonStyle(.plain)
                                
                                Button {
                                    UIPasteboard.general.string = invoice
                                } label: {
                                    Image(systemName: "doc.on.doc")
                                        .font(.system(size: 18, weight: .medium))
                                        .frame(width: 50, height: 50)
                                        .background(.ultraThinMaterial, in: Circle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.bottom, 80)
                    }
                    .padding(.horizontal, 24)
                } else {
                    // Amount entry view
                    Spacer()

                    NumberPad(amount: $amount)
                        .padding(.horizontal, 24)

                    Spacer()
                        .frame(height: 16)

                    // Create Invoice button
                    if #available(iOS 26, *) {
                        Button {
                            Task { await createInvoice() }
                        } label: {
                            Label("Create Invoice", systemImage: "bolt.fill")
                                .font(.subheadline)
                                .foregroundStyle(amountValue > 0 ? .black : .secondary)
                                .frame(width: 200, height: 44)
                        }
                        .buttonStyle(.glassProminent)
                        .controlSize(.small)
                        .disabled(amountValue == 0)
                        .padding(.bottom, 8)
                        .safeAreaPadding(.bottom, 24)
                    } else {
                        Button {
                            Task { await createInvoice() }
                        } label: {
                            Label("Create Invoice", systemImage: "bolt.fill")
                                .font(.subheadline)
                                .foregroundStyle(.white)
                                .frame(width: 200, height: 44)
                                .background(amountValue == 0 ? AnyShapeStyle(.primary.opacity(0.3)) : AnyShapeStyle(.primary), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .disabled(amountValue == 0)
                        .padding(.bottom, 36)
                    }
                }

                if !isAmountEntry {
                    Spacer()
                }
            }

            if isAmountEntry {
                VStack(spacing: 4) {
                    Text(displayAmount)
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.2), value: amount)

                    Text("₿")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 104)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, isAmountEntry ? 0 : 60)
        .onDisappear {
            stopPaymentPolling()
        }
    }

    // MARK: - Ecash Receive View

    @ViewBuilder
    private var ecashReceiveView: some View {
        ZStack {
            if tokenSuccess {
                // Success state
                VStack(spacing: 24) {
                    Spacer()

                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 64))
                        .foregroundStyle(.green)

                    Text("Token received!")
                        .font(.title2.bold())

                    Spacer()
                }
            } else {
                GeometryReader { proxy in
                    let scannerHeight = min(proxy.size.height * 0.6, 460)

                    VStack(spacing: 16) {
                        InlineScannerView { scannedCode in
                            handleScannedCode(scannedCode)
                        }
                        .frame(height: scannerHeight)

                        if #available(iOS 26, *) {
                            Button {
                                handlePasteFromClipboard()
                            } label: {
                                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                                    .font(.subheadline)
                                    .frame(width: 200, height: 44)
                            }
                            .buttonStyle(.glass)
                            .controlSize(.small)
                        } else {
                            Button {
                                handlePasteFromClipboard()
                            } label: {
                                Label("Paste from Clipboard", systemImage: "doc.on.clipboard")
                                    .font(.subheadline)
                                    .frame(width: 200, height: 44)
                                    .background(.ultraThinMaterial, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }

                        Spacer(minLength: 0)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, 20)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Empty State View

    @ViewBuilder
    private var emptyStateView: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "arrow.down.circle")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)

            Text("Connect a Mint")
                .font(.title2.bold())

            Text("Add a Cashu mint to start receiving ₿")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            if #available(iOS 26, *) {
                Button {
                    showMintSetup = true
                } label: {
                    Label("Add Mint", systemImage: "plus")
                        .font(.headline)
                        .frame(width: 200)
                        .frame(height: 50)
                }
                .buttonStyle(.glassProminent)
            } else {
                Button {
                    showMintSetup = true
                } label: {
                    Label("Add Mint", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(width: 200)
                        .frame(height: 50)
                        .background(.primary, in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer()
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Helper Methods

    private func handlePasteFromClipboard() {
        guard let clipboardContent = UIPasteboard.general.string else { return }
        
        let trimmed = clipboardContent.trimmingCharacters(in: .whitespacesAndNewlines)
        handleScannedCode(trimmed)
    }
    
    private func handleScannedCode(_ code: String) {
        // Check if it's a Cashu token
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("cashuA") || trimmed.hasPrefix("cashu") else {
            // Not a Cashu token
            errorMessage = "Invalid Cashu token format"
            return
        }
        
        // Switch to ecash mode if not already
        if receiveMethod != .ecash {
            receiveMethod = .ecash
        }
        
        // Automatically decode and show token details
        Task {
            await decodeAndShowTokenDetails(trimmed)
        }
    }
    
    private func decodeAndShowTokenDetails(_ tokenString: String) async {
        isDecodingToken = true
        defer { isDecodingToken = false }
        
        do {
            // Parse the token
            let token = try Token.fromString(encodedToken: tokenString)
            
            // Extract token details from the encoded string
            // Cashu token format: cashuA<base64_json>
            let tokenPrefix = tokenString.hasPrefix("cashuA") ? "cashuA" : "cashu"
            let base64Part = String(tokenString.dropFirst(tokenPrefix.count))
            
            guard let data = Data(base64Encoded: base64Part),
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let tokenArray = json["token"] as? [[String: Any]],
                  let firstToken = tokenArray.first,
                  let mintURL = firstToken["mint"] as? String else {
                await MainActor.run {
                    errorMessage = "Could not extract token details"
                }
                return
            }
            
            // Calculate total amount from proofs
            var totalAmount: UInt64 = 0
            if let proofs = firstToken["proofs"] as? [[String: Any]] {
                for proof in proofs {
                    if let amount = proof["amount"] as? Int {
                        totalAmount += UInt64(amount)
                    } else if let amountStr = proof["amount"] as? String, let amount = UInt64(amountStr) {
                        totalAmount += amount
                    }
                }
            }
            
            // Show token details
            await MainActor.run {
                detectedToken = TokenDetails(
                    amount: totalAmount,
                    mintURL: mintURL,
                    tokenString: tokenString
                )
                errorMessage = nil
            }
        } catch {
            await MainActor.run {
                errorMessage = "Invalid Cashu token format: \(error.localizedDescription)"
            }
        }
    }

    private func resetLightningState() {
        stopPaymentPolling()
        amount = ""
        invoice = nil
        quoteId = nil
        isLoading = false
        errorMessage = nil
        isPaid = false
        checkingPayment = false
        invoiceAmount = 0
    }

    private func createInvoice() async {
        guard amountValue > 0 else { return }

        isLoading = true
        errorMessage = nil
        invoiceAmount = amountValue

        do {
            let quote = try await wallet.createMintQuote(amount: amountValue)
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
            await wallet.updateBalance()
            stopPaymentPolling()
        } catch {
            // Payment not yet received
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
                    await wallet.updateBalance()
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
    
    private func shareInvoice(_ invoice: String) {
        let activityVC = UIActivityViewController(
            activityItems: [invoice],
            applicationActivities: nil
        )
        
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let window = windowScene.windows.first,
           let rootVC = window.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }

    private func generateQRCode(from string: String) -> UIImage? {
        let context = CIContext()
        let filter = CIFilter.qrCodeGenerator()

        filter.message = Data(string.uppercased().utf8)
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }

        let scale = 10.0
        let scaledImage = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))

        guard let cgImage = context.createCGImage(scaledImage, from: scaledImage.extent) else {
            return nil
        }

        return UIImage(cgImage: cgImage)
    }
}

#Preview {
    ReceiveTabView()
        .environment(PreviewHelper.mockWalletManager)
}
