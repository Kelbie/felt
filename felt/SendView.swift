//
//  SendView.swift
//  felt
//

import SwiftUI
import SwiftData
import CoreImage.CIFilterBuiltins
import UIKit

enum SendMethod: String, CaseIterable, Hashable {
    case ecash
    case lightning
}

struct SendView: View {

    @Environment(WalletManager.self) private var wallet
    @State private var amount = ""
    @State private var showMintSetup = false
    @State private var showTokenSheet = false
    @State private var showScanner = false
    @State private var generatedToken: String?
    @State private var sendMethod: SendMethod? = .ecash
    @State private var navigationPath = NavigationPath()

    private var displayAmount: String {
        if amount.isEmpty {
            return "0"
        }
        return amount
    }

    private var amountValue: UInt64 {
        guard let value = UInt64(amount) else { return 0 }
        return value
    }

    private var canSend: Bool {
        wallet.hasMint && amountValue > 0 && amountValue <= wallet.balance
    }

    var body: some View {
        NavigationStack(path: $navigationPath) {
            ZStack {
                if wallet.hasMint {
                    mainContent
                } else {
                    emptyStateContent
                }
            }
            .navigationDestination(for: LightningSendDestination.self) { destination in
                LightningSendView(amount: destination.amount, navigationPath: $navigationPath)
            }
            .navigationDestination(for: TokenShareDestination.self) { destination in
                TokenShareSheet(token: destination.token, amount: destination.amount, navigationPath: $navigationPath)
            }
        }
        .fullScreenCover(isPresented: $showMintSetup) {
            MintSetupView()
        }
        .sheet(isPresented: $showScanner) {
            ScannerView(onScan: { scannedCode in
                // Handle scanned code - could be used for lightning invoices or ecash tokens
                // For now, just dismiss
            })
        }
    }
    
    // MARK: - Main Content
    
    private var mainContent: some View {
        ZStack {
            VStack(spacing: 0) {
                Spacer()

                // Number pad
                NumberPad(amount: $amount)
                    .padding(.horizontal, 24)

                Spacer()
                    .frame(height: 16)

                // Send button
                if #available(iOS 26, *) {
                    Button {
                        handleSend()
                    } label: {
                        Label(sendButtonLabel, systemImage: "arrow.up")
                            .font(.subheadline)
                            .foregroundStyle(canSend ? .black : .secondary)
                            .frame(width: 200, height: 44)
                    }
                    .buttonStyle(.glassProminent)
                    .controlSize(.small)
                    .disabled(!canSend)
                    .padding(.bottom, 8)
                    .safeAreaPadding(.bottom, 24)
                } else {
                    Button {
                        handleSend()
                    } label: {
                        Label(sendButtonLabel, systemImage: "arrow.up")
                            .font(.subheadline)
                            .foregroundStyle(.white)
                            .frame(width: 200, height: 44)
                            .background(canSend ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(0.3)))
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!canSend)
                    .padding(.bottom, 36)
                }
            }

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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .top) {
            // Title at top center
            Text("Send")
                .font(.title2.bold())
                .padding(.top, 8)
        }
        .overlay(alignment: .topLeading) {
            // Scan button - top left
            Button {
                showScanner = true
            } label: {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .padding(.top, 8)
            .padding(.leading, 16)
        }
        .overlay(alignment: .topTrailing) {
            // Toolbar with selection - top right
            ToolbarButtonGroup(
                buttons: [
                    ToolbarButton(id: "ecash", icon: "dollarsign.circle.fill", color: .green) {
                        // Selection handled by binding
                    },
                    ToolbarButton(id: "lightning", icon: "bolt.fill", color: .yellow) {
                        // Selection handled by binding
                    }
                ],
                selection: $sendMethod,
                selectionMap: [
                    "ecash": .ecash,
                    "lightning": .lightning
                ]
            )
            .padding(.top, 8)
            .padding(.trailing, 16)
        }
    }
    
    // MARK: - Empty State
    
    private var emptyStateContent: some View {
        VStack(spacing: 24) {
            Spacer()

            Image(systemName: "arrow.up.circle")
                .font(.system(size: 64))
                .foregroundStyle(.secondary)

            Text("Connect a Mint")
                .font(.title2.bold())

            Text("Add a Cashu mint to start sending ₿")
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

    // MARK: - Helpers
    
    private var sendButtonLabel: String {
        switch sendMethod {
        case .ecash:
            return "Send Ecash"
        case .lightning:
            return "Send Lightning"
        case .none:
            return "Send"
        }
    }

    private func handleSend() {
        guard wallet.hasMint else {
            showMintSetup = true
            return
        }

        if sendMethod == .lightning {
            navigationPath.append(LightningSendDestination(amount: amountValue))
        } else {
            Task {
                do {
                    let token = try await wallet.send(amount: amountValue)
                    generatedToken = token
                    let sentAmount = amountValue
                    amount = ""
                    navigationPath.append(TokenShareDestination(token: token, amount: sentAmount))
                } catch {
                    // Error is handled by WalletManager
                }
            }
        }
    }
}

// MARK: - Navigation Destinations

struct LightningSendDestination: Hashable {
    let amount: UInt64
}

struct TokenShareDestination: Hashable {
    let token: String
    let amount: UInt64
}

// MARK: - Token Share Sheet (now a pushed view)

struct TokenShareSheet: View {
    let token: String
    let amount: UInt64
    @Binding var navigationPath: NavigationPath
    @State private var showScanner = false

    var body: some View {
        ZStack {
            Color(uiColor: .systemBackground)
                .ignoresSafeArea()
            
            VStack(spacing: 16) {
                Spacer()

                // Amount - large and prominent, above QR
                HStack(spacing: 0) {
                    Text("₿")
                        .foregroundStyle(.secondary)
                    Text("\(amount)")
                        .monospacedDigit()
                }
                .font(.system(size: 72, weight: .bold, design: .rounded))

                // QR Code
                if let qrImage = generateQRCode(from: token) {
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

                // Token card with expandable text and copy button
                TokenCard(token: token)
                    .padding(.top, 8)

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 80)
        }
        .navigationTitle("Send")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    navigationPath.removeLast(navigationPath.count)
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
            ScannerView()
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
    SendView()
        .environment(PreviewHelper.mockWalletManager)
}
