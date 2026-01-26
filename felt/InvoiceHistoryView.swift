//
//  InvoiceHistoryView.swift
//  felt
//

import SwiftUI
import SwiftData
import CoreImage.CIFilterBuiltins

// MARK: - Invoice History View

struct InvoiceHistoryView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    @State private var selectedInvoice: LightningInvoice?
    
    var body: some View {
        NavigationStack {
            List {
                if wallet.lightningInvoices.isEmpty {
                    Text("No invoices yet")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(wallet.lightningInvoices) { invoice in
                        Button {
                            selectedInvoice = invoice
                        } label: {
                            InvoiceRow(invoice: invoice)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Invoices")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                    }
                }
            }
            .fullScreenCover(item: $selectedInvoice) { invoice in
                InvoiceDetailView(invoice: invoice, showCheckPayment: true)
            }
        }
    }
}

// MARK: - Invoice Row

struct InvoiceRow: View {
    let invoice: LightningInvoice
    @State private var timeRemaining: TimeInterval = 0
    @State private var timer: Timer?
    
    var body: some View {
        HStack(spacing: 12) {
            // Left side: Status icon and info
            Circle()
                .fill(statusColor.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: statusIcon)
                        .foregroundStyle(statusColor)
                }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(statusText)
                    .font(.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(invoice.isPaid ? .green : .primary)
                
                if invoice.isActive && timeRemaining > 0 {
                    // Countdown timer
                    Text(formattedTimeRemaining)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                } else {
                    // Creation time
                    Text(invoice.createdAt, style: .relative)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            
            Spacer()
            
            // Right side: Amount
            Text("₿\(invoice.amount)")
                .font(.subheadline)
                .fontWeight(.semibold)
        }
        .padding(.vertical, 2)
        .onAppear {
            startTimer()
        }
        .onDisappear {
            stopTimer()
        }
    }
    
    private var statusText: String {
        if invoice.isPaid {
            return "Paid"
        } else if invoice.isExpired {
            return "Expired"
        } else {
            return "Pending"
        }
    }
    
    private var statusIcon: String {
        if invoice.isPaid {
            return "checkmark.circle.fill"
        } else if invoice.isExpired {
            return "clock.badge.xmark"
        } else {
            return "bolt.fill"
        }
    }
    
    private var statusColor: Color {
        if invoice.isPaid {
            return .green
        } else if invoice.isExpired {
            return .secondary
        } else {
            return .yellow
        }
    }
    
    private var formattedTimeRemaining: String {
        let hours = Int(timeRemaining) / 3600
        let minutes = (Int(timeRemaining) % 3600) / 60
        let seconds = Int(timeRemaining) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d left", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d left", minutes, seconds)
        }
    }
    
    private func startTimer() {
        timeRemaining = invoice.timeRemaining
        guard invoice.isActive else { return }
        
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            timeRemaining = invoice.timeRemaining
            if timeRemaining <= 0 {
                stopTimer()
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }
}

// MARK: - Invoice Detail View

struct InvoiceDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    let invoice: LightningInvoice
    var showCheckPayment: Bool = false
    @State private var timeRemaining: TimeInterval = 0
    @State private var timer: Timer?
    @State private var isCheckingPayment = false
    
    var body: some View {
        NavigationStack {
            ZStack {
                Color(uiColor: .systemBackground)
                    .ignoresSafeArea()
                
                VStack(spacing: 16) {
                    Spacer()
                    
                    // Status badge
                    statusBadge
                    
                    // Amount - large and prominent, above QR
                    HStack(spacing: 0) {
                        Text("₿")
                            .foregroundStyle(.secondary)
                        Text("\(invoice.amount)")
                            .monospacedDigit()
                    }
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    
                    // QR Code - reusing exact same style as ReceiveTabView
                    if let qrImage = generateQRCode(from: invoice.paymentRequest) {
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
                            .opacity(invoice.isActive ? 1.0 : 0.5)
                    }
                    
                    // Invoice card with expandable address and copy button
                    InvoiceCard(invoice: invoice.paymentRequest)
                        .padding(.top, 8)
                        .opacity(invoice.isActive ? 1.0 : 0.7)
                    
                    // Status indicator
                    if invoice.isPaid {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text("Payment received")
                                .font(.caption)
                                .foregroundStyle(.green)
                        }
                        .padding(.top, 4)
                    } else if invoice.isExpired {
                        HStack(spacing: 8) {
                            Image(systemName: "clock.badge.xmark")
                                .foregroundStyle(.secondary)
                            Text("Invoice expired")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.top, 4)
                    } else if invoice.isActive && timeRemaining > 0 {
                        HStack(spacing: 8) {
                            Image(systemName: "clock")
                                .foregroundStyle(.secondary)
                            Text("Expires in \(formattedTimeRemaining)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        }
                        .padding(.top, 4)
                    }

                    if showCheckPayment && !invoice.isPaid && !invoice.isExpired {
                        if #available(iOS 26, *) {
                            Button {
                                Task { await checkPayment() }
                            } label: {
                                if isCheckingPayment {
                                    ProgressView()
                                        .tint(.primary)
                                } else {
                                    Text("Check payment")
                                        .font(.subheadline)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .buttonStyle(.glass)
                            .padding(.top, 12)
                        } else {
                            Button {
                                Task { await checkPayment() }
                            } label: {
                                if isCheckingPayment {
                                    ProgressView()
                                        .tint(.primary)
                                } else {
                                    Text("Check payment")
                                        .font(.subheadline)
                                }
                            }
                            .frame(maxWidth: .infinity)
                            .frame(height: 44)
                            .background(.ultraThinMaterial, in: Capsule())
                            .buttonStyle(.plain)
                            .padding(.top, 12)
                        }
                    }
                    
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 80)
            }
            .navigationTitle("Invoice")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                    }
                }
            }
            .onAppear {
                startTimer()
            }
            .onDisappear {
                stopTimer()
            }
        }
    }
    
    @ViewBuilder
    private var statusBadge: some View {
        if invoice.isPaid {
            HStack(spacing: 6) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 8, height: 8)
                Text(statusText)
                    .font(.caption)
                    .fontWeight(.medium)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(statusColor.opacity(0.15), in: Capsule())
        } else {
            Text(statusText)
                .font(.caption)
                .fontWeight(.medium)
                .foregroundStyle(.primary)
        }
    }
    
    private var statusText: String {
        if invoice.isPaid {
            return "Paid"
        } else if invoice.isExpired {
            return "Expired"
        } else {
            return "Pending"
        }
    }
    
    private var statusColor: Color {
        if invoice.isPaid {
            return .green
        } else if invoice.isExpired {
            return .secondary
        } else {
            return .yellow
        }
    }
    
    private var formattedTimeRemaining: String {
        let hours = Int(timeRemaining) / 3600
        let minutes = (Int(timeRemaining) % 3600) / 60
        let seconds = Int(timeRemaining) % 60
        
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, seconds)
        } else {
            return String(format: "%d:%02d", minutes, seconds)
        }
    }
    
    private func startTimer() {
        timeRemaining = invoice.timeRemaining
        guard invoice.isActive else { return }
        
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { _ in
            timeRemaining = invoice.timeRemaining
            if timeRemaining <= 0 {
                stopTimer()
            }
        }
    }
    
    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    private func checkPayment() async {
        guard !isCheckingPayment else { return }
        isCheckingPayment = true
        defer { isCheckingPayment = false }

        do {
            try await wallet.checkMintQuoteAndMint(quoteId: invoice.quoteId)
            await wallet.updateBalance()
        } catch {
            // Ignore errors here; invoice status will reflect when paid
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
    InvoiceHistoryView()
        .environment(PreviewHelper.mockWalletManager)
}
