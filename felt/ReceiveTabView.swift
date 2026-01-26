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
    @Environment(\.scenePhase) private var scenePhase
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
    @State private var invoiceExpiresAt: Date?
    @State private var invoiceTimeRemaining: TimeInterval = 0
    @State private var invoiceTimer: Timer?

    // Ecash receive state
    @State private var tokenSuccess = false
    @State private var showPasteSuccess = false
    
    // Invoice history
    @State private var showInvoiceHistory = false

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
                                    ToolbarButton(id: "ecash", icon: "dollarsign.circle.fill", color: .green) {
                                        // Selection handled by binding
                                    },
                                    ToolbarButton(id: "lightning", icon: "bolt.fill", color: .yellow) {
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
                    
                    // Invoices button - top left (only in lightning mode)
                    if receiveMethod == .lightning {
                        VStack {
                            HStack {
                                Button {
                                    showInvoiceHistory = true
                                } label: {
                                    Image(systemName: "list.bullet.rectangle")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(.primary)
                                        .frame(width: 44, height: 44)
                                        .background(.ultraThinMaterial, in: Circle())
                                }
                                Spacer()
                            }
                            Spacer()
                        }
                        .padding(.top, 8)
                        .padding(.leading, 16)
                    }
                }
            } else {
                // Empty state when no mint connected
                emptyStateView
            }
        }
        .sheet(isPresented: $showMintSetup) {
            MintSetupView()
        }
        .fullScreenCover(isPresented: $showInvoiceHistory) {
            InvoiceHistoryView()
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
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                resumeLightningMonitoringIfNeeded()
            }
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
                            HStack(spacing: 0) {
                                Text("₿")
                                    .foregroundStyle(.secondary)
                                Text("\(invoiceAmount)")
                                    .monospacedDigit()
                            }
                            .font(.system(size: 56, weight: .bold, design: .rounded))
                        }

                        // QR Code - fixed size, never changes
                        if let qrImage = generateQRCode(from: invoice) {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 220, height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 16))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 16)
                                        .stroke(Color.primary.opacity(0.1), lineWidth: 1)
                                )
                        }

                        // Invoice card with expandable address and copy button
                        InvoiceCard(invoice: invoice)
                            .padding(.top, 8)

                        if invoiceTimeRemaining > 0 {
                            Text(formattedInvoiceTimeRemaining)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                                .padding(.top, 4)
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
                        .padding(.top, 16)

                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 80)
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
                HStack(spacing: 0) {
                    Text("₿")
                        .foregroundStyle(.secondary)
                    Text(displayAmount)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.2), value: amount)
                }
                .font(.system(size: 72, weight: .bold, design: .rounded))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .padding(.top, 104)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.bottom, isAmountEntry ? 0 : 60)
        .onDisappear {
            stopPaymentPolling()
            stopInvoiceCountdown()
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
                InlineScannerView { scannedCode in
                    handleScannedCode(scannedCode)
                }
                .ignoresSafeArea()
                
                // Paste button overlay at bottom
                VStack {
                    Spacer()
                    
                    Button {
                        pasteTokenFromClipboard()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: showPasteSuccess ? "checkmark" : "doc.on.clipboard")
                                .contentTransition(.symbolEffect(.replace))
                            Text(showPasteSuccess ? "Pasted!" : "Paste Token")
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 100) // Above tab bar
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
    
    private func pasteTokenFromClipboard() {
        guard let pastedString = UIPasteboard.general.string else { return }
        
        let trimmed = pastedString.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Check if it's a Cashu token
        guard trimmed.lowercased().hasPrefix("cashu") else {
            // Not a Cashu token - could show an error, but for now silently ignore
            return
        }
        
        // Show paste success animation
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
            showPasteSuccess = true
        }
        
        // Decode and show token details
        Task {
            await decodeAndShowTokenDetails(trimmed)
            
            // Reset paste button after a moment
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            await MainActor.run {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    showPasteSuccess = false
                }
            }
        }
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

    private func handleScannedCode(_ code: String) {
        // Check if it's a Cashu token (supports V3: cashuA and V4: cashuB)
        let trimmed = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.lowercased().hasPrefix("cashu") else {
            // Not a Cashu token - silently ignore non-cashu QR codes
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
            // Parse the token using CDK - this handles both V3 (cashuA) and V4 (cashuB) formats
            let token = try Token.fromString(encodedToken: tokenString)
            
            // Try to extract mint URL and amount
            // For V3 tokens (cashuA), we need to parse the base64 JSON
            var mintURL: String?
            var totalAmount: UInt64 = 0
            
            if tokenString.hasPrefix("cashuA") {
                // V3 token format: cashuA<base64_json>
                let base64Part = String(tokenString.dropFirst(6)) // Remove "cashuA"
                
                if let data = Data(base64Encoded: base64Part),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                   let tokenArray = json["token"] as? [[String: Any]],
                   let firstToken = tokenArray.first {
                    
                    mintURL = firstToken["mint"] as? String
                    
                    // Calculate total amount from proofs
                    if let proofs = firstToken["proofs"] as? [[String: Any]] {
                        for proof in proofs {
                            if let amount = proof["amount"] as? Int {
                                totalAmount += UInt64(amount)
                            } else if let amountStr = proof["amount"] as? String, let amount = UInt64(amountStr) {
                                totalAmount += amount
                            }
                        }
                    }
                }
            } else if tokenString.hasPrefix("cashuB") {
                // V4 token format - CBOR encoded
                // CDK handles parsing, but we need a different approach for extracting details
                // For now, try to get details from the Token object if available
                // Fallback: show a generic message and let the claim process extract details
                mintURL = "Unknown mint (V4 token)"
                totalAmount = 0 // Will be determined on claim
            }
            
            guard let extractedMintURL = mintURL else {
                await MainActor.run {
                    errorMessage = "Could not extract token details"
                }
                return
            }
            
            // Show token details
            await MainActor.run {
                detectedToken = TokenDetails(
                    amount: totalAmount,
                    mintURL: extractedMintURL,
                    tokenString: tokenString
                )
                errorMessage = nil
            }
        } catch {
            await MainActor.run {
                errorMessage = "Invalid Cashu token: \(error.localizedDescription)"
            }
        }
    }

    private func resetLightningState() {
        stopPaymentPolling()
        stopInvoiceCountdown()
        amount = ""
        invoice = nil
        quoteId = nil
        isLoading = false
        errorMessage = nil
        isPaid = false
        checkingPayment = false
        invoiceAmount = 0
        invoiceExpiresAt = nil
        invoiceTimeRemaining = 0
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
            invoiceExpiresAt = Date().addingTimeInterval(3600)
            startInvoiceCountdown()
            isLoading = false
            startPaymentPolling()
        } catch {
            errorMessage = error.localizedDescription
            isLoading = false
        }
    }

    private var formattedInvoiceTimeRemaining: String {
        let hours = Int(invoiceTimeRemaining) / 3600
        let minutes = (Int(invoiceTimeRemaining) % 3600) / 60
        let seconds = Int(invoiceTimeRemaining) % 60

        if hours > 0 {
            return String(format: "%d:%02d:%02d left", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d left", minutes, seconds)
        }
    }

    private func startInvoiceCountdown() {
        guard let expiresAt = invoiceExpiresAt else { return }
        invoiceTimeRemaining = max(0, expiresAt.timeIntervalSince(Date()))

        guard invoiceTimeRemaining > 0 else {
            stopInvoiceCountdown()
            return
        }

        invoiceTimer?.invalidate()
        invoiceTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            guard let expiresAt = invoiceExpiresAt else { return }
            invoiceTimeRemaining = max(0, expiresAt.timeIntervalSince(Date()))
            if invoiceTimeRemaining <= 0 {
                stopInvoiceCountdown()
            }
        }
    }

    private func stopInvoiceCountdown() {
        invoiceTimer?.invalidate()
        invoiceTimer = nil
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

    private func resumeLightningMonitoringIfNeeded() {
        guard receiveMethod == .lightning,
              invoice != nil,
              !isPaid,
              quoteId != nil else {
            return
        }

        startPaymentPolling()
        Task {
            await refreshLightningPaymentStatus()
        }
    }

    private func refreshLightningPaymentStatus() async {
        guard let quoteId else { return }
        do {
            try await wallet.checkMintQuoteAndMint(quoteId: quoteId)
            isPaid = true
            await wallet.updateBalance()
            stopPaymentPolling()
        } catch {
            // Ignore errors when resuming; polling will continue
        }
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
