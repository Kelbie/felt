//
//  TokenDetailsView.swift
//  felt
//

import SwiftUI
import CashuDevKit

struct TokenDetails: Identifiable {
    let id = UUID()
    let amount: UInt64
    let mintURL: String
    let tokenString: String
}

struct TokenDetailsView: View {
    @Environment(WalletManager.self) private var wallet
    let tokenDetails: TokenDetails
    let onConfirm: () -> Void
    let onCancel: () -> Void
    
    @State private var isClaiming = false
    @State private var errorMessage: String?
    
    var body: some View {
        VStack(spacing: 24) {
            // Token icon
            Image(systemName: "dollarsign.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)

            Text("Token Detected")
                .font(.title2.bold())

            // Token details
            VStack(spacing: 16) {
                // Amount
                VStack(spacing: 4) {
                    Text("Amount")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text("\(tokenDetails.amount) ₿")
                        .font(.title)
                        .monospacedDigit()
                }
                .padding()
                .frame(maxWidth: .infinity)
                .background(.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12))

                // Mint URL
                VStack(alignment: .leading, spacing: 4) {
                    Text("Mint")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Text(tokenDetails.mintURL)
                        .font(.caption)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                }
                .padding()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.primary.opacity(0.05))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(.horizontal, 24)

            if let errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
                    .padding(.horizontal, 24)
            }
            
            Spacer()
            
            // Action buttons
            VStack(spacing: 12) {
                if #available(iOS 26, *) {
                    Button {
                        Task {
                            await claimToken()
                        }
                    } label: {
                        if isClaiming {
                            ProgressView()
                        } else {
                            Text("Claim Token")
                        }
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .buttonStyle(.glassProminent)
                    .disabled(isClaiming)

                    Button {
                        onCancel()
                    } label: {
                        Text("Cancel")
                    }
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .buttonStyle(.glass)
                } else {
                    Button {
                        Task {
                            await claimToken()
                        }
                    } label: {
                        if isClaiming {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text("Claim Token")
                        }
                    }
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(.primary, in: Capsule())
                    .buttonStyle(.plain)
                    .disabled(isClaiming)

                    Button {
                        onCancel()
                    } label: {
                        Text("Cancel")
                    }
                    .font(.headline)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 56)
                    .background(.ultraThinMaterial, in: Capsule())
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.bottom, 16)
        }
        .padding(.top, 32)
    }
    
    private func claimToken() async {
        isClaiming = true
        errorMessage = nil
        
        do {
            try await wallet.receiveToken(tokenDetails.tokenString)
            await MainActor.run {
                isClaiming = false
                onConfirm()
            }
        } catch {
            await MainActor.run {
                isClaiming = false
                errorMessage = error.localizedDescription
            }
        }
    }
}
