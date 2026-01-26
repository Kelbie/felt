//
//  HomeView.swift
//  felt
//

import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(WalletManager.self) private var wallet
    @State private var amount = ""
    @State private var showReceive = false
    @State private var showMintSetup = false

    private var displayAmount: String {
        if amount.isEmpty {
            return "0"
        }
        return amount
    }

    private var amountValue: UInt64 {
        guard let value = Double(amount) else { return 0 }
        return UInt64(value) // sats as whole units
    }

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            // Amount display with sats label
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

            Spacer()

            // Number pad
            NumberPad(amount: $amount)
                .padding(.horizontal, 24)

            Spacer()
                .frame(height: 32)

            // Send/Receive buttons with Liquid Glass
            if #available(iOS 26, *) {
                GlassEffectContainer(spacing: 16) {
                    HStack(spacing: 16) {
                        // Receive button (down arrow)
                        Button {
                            handleReceive()
                        } label: {
                            Label("Receive", systemImage: "arrow.down")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                        .buttonStyle(.glass)

                        // Send button (up arrow)
                        Button {
                            handleSend()
                        } label: {
                            Label("Send", systemImage: "arrow.up")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                                .frame(height: 56)
                        }
                        .buttonStyle(.glassProminent)
                        .disabled(amount.isEmpty || amountValue == 0)
                        .opacity(amount.isEmpty || amountValue == 0 ? 0.5 : 1)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            } else {
                // Fallback for earlier iOS versions
                HStack(spacing: 16) {
                    Button {
                        handleReceive()
                    } label: {
                        Label("Receive", systemImage: "arrow.down")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(.ultraThinMaterial, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        handleSend()
                    } label: {
                        Label("Send", systemImage: "arrow.up")
                            .font(.headline)
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 56)
                            .background(.primary, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(amount.isEmpty || amountValue == 0)
                    .opacity(amount.isEmpty || amountValue == 0 ? 0.5 : 1)
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            }
        }
        .sheet(isPresented: $showReceive) {
            ReceiveView(amount: amountValue)
        }
        .sheet(isPresented: $showMintSetup) {
            MintSetupView()
        }
    }

    private func handleReceive() {
        if wallet.hasMint {
            showReceive = true
        } else {
            showMintSetup = true
        }
    }

    private func handleSend() {
        if wallet.hasMint {
            // TODO: Implement send flow
        } else {
            showMintSetup = true
        }
    }
}

#Preview {
    HomeView()
        .environment(PreviewHelper.mockWalletManager)
}
