//
//  SendView.swift
//  felt
//

import SwiftUI
import SwiftData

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
                                    .frame(width: 200, height: 44)
                            }
                            .buttonStyle(.glassProminent)
                            .controlSize(.small)
                            .disabled(!canSend)
                            .opacity(canSend ? 1 : 0.5)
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
                                ToolbarButton(id: "ecash", icon: "dollarsign.circle") {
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
        .sheet(isPresented: $showMintSetup) {
            MintSetupView()
        }
        .sheet(isPresented: $showTokenSheet) {
            if let token = generatedToken {
                TokenShareSheet(token: token, amount: amountValue)
            }
        }
        .sheet(isPresented: $showLightningSend) {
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
    @State private var copied = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 32) {
                Spacer()

                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(.green)

                VStack(spacing: 8) {
                    Text("Token Created")
                        .font(.title2.bold())

                    Text("\(amount) ₿")
                        .font(.body)
                        .foregroundStyle(.secondary)
                }

                // Token preview
                Text(token.prefix(50) + "...")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding()
                    .background(.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal, 24)

                Spacer()

                // Copy button
                if #available(iOS 26, *) {
                    Button {
                        UIPasteboard.general.string = token
                        copied = true
                    } label: {
                        Label(copied ? "Copied!" : "Copy Token", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                    }
                    .buttonStyle(.glassProminent)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                } else {
                    Button {
                        UIPasteboard.general.string = token
                        copied = true
                    } label: {
                        Label(copied ? "Copied!" : "Copy Token", systemImage: copied ? "checkmark" : "doc.on.doc")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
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
        }
    }
}

#Preview {
    SendView()
        .environment(PreviewHelper.mockWalletManager)
}
