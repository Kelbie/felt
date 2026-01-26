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
    @State private var showLightningSend = false
    @State private var showScanner = false
    @State private var generatedToken: String?
    @State private var sendMethod: SendMethod? = .ecash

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
        ZStack {
            if wallet.hasMint {
                // Main content when mint is connected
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

                // Title at top center
                VStack {
                    Text("Send")
                        .font(.title2.bold())
                        .padding(.top, 8)
                    Spacer()
                }

                // Scan button - top left
                VStack {
                    HStack {
                        if #available(iOS 26, *) {
                            GlassEffectContainer(spacing: 0) {
                                Button {
                                    showScanner = true
                                } label: {
                                    Image(systemName: "qrcode.viewfinder")
                                        .font(.system(size: 15, weight: .medium))
                                        .foregroundStyle(.primary)
                                        .frame(width: 36, height: 36)
                                }
                                .buttonStyle(.plain)
                                .padding(4)
                                .glassEffect(.regular, in: .circle)
                            }
                        } else {
                            Button {
                                showScanner = true
                            } label: {
                                Image(systemName: "qrcode.viewfinder")
                                    .font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(.primary)
                                    .frame(width: 36, height: 36)
                            }
                            .buttonStyle(.plain)
                            .padding(4)
                            .background(.ultraThinMaterial, in: Circle())
                        }
                        Spacer()
                    }
                    Spacer()
                }
                .padding(.top, 8)
                .padding(.leading, 16)

                // Toolbar with selection - top right
                VStack {
                    HStack {
                        Spacer()
                        ToolbarButtonGroup(
                            buttons: [
                                ToolbarButton(id: "ecash", icon: "dollarsign.circle.fill") {
                                    // Selection handled by binding
                                },
                                ToolbarButton(id: "lightning", icon: "bolt.fill") {
                                    // Selection handled by binding
                                }
                            ],
                            selection: $sendMethod,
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
            } else {
                // Empty state when no mint connected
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
        }
        .fullScreenCover(isPresented: $showMintSetup) {
            MintSetupView()
        }
        .fullScreenCover(isPresented: $showTokenSheet) {
            if let token = generatedToken {
                TokenShareSheet(token: token, amount: amountValue)
            }
        }
        .fullScreenCover(isPresented: $showLightningSend) {
            LightningSendView(amount: amountValue)
        }
        .sheet(isPresented: $showScanner) {
            ScannerView(onScan: { scannedCode in
                // Handle scanned code - could be used for lightning invoices or ecash tokens
                // For now, just dismiss
            })
        }
    }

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
            showLightningSend = true
        } else {
            Task {
                do {
                    let token = try await wallet.send(amount: amountValue)
                    generatedToken = token
                    amount = ""
                    showTokenSheet = true
                } catch {
                    // Error is handled by WalletManager
                }
            }
        }
    }
}

struct TokenShareSheet: View {
    @Environment(\.dismiss) private var dismiss
    let token: String
    let amount: UInt64

    var body: some View {
        NavigationStack {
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
