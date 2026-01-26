//
//  MintSetupView.swift
//  felt
//

import SwiftUI
import CashuDevKit

struct MintSetupView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    @State private var mintURL = ""
    @State private var isConnecting = false
    @State private var errorMessage: String?
    @State private var showTokenConfirmation = false
    @State private var detectedMintURL: String?
    @State private var tokenAmount: UInt64?

    private var trimmedURL: String {
        mintURL.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // Normalize URL by auto-prepending https:// if needed
    private func normalizeURL(_ input: String) -> String {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return trimmed }
        
        // Check if it's a Cashu token
        if trimmed.hasPrefix("cashuA") || trimmed.hasPrefix("cashu") {
            return trimmed // Return as-is, will be handled separately
        }
        
        // If it already has a scheme, return as-is
        if trimmed.contains("://") {
            return trimmed
        }
        
        // Auto-prepend https://
        return "https://\(trimmed)"
    }

    private var normalizedURL: String {
        normalizeURL(trimmedURL)
    }

    private var isValidURL: Bool {
        let urlString = normalizedURL
        guard !urlString.isEmpty else { return false }
        
        // Check if it's a Cashu token (starts with cashuA or cashu)
        if urlString.hasPrefix("cashuA") || urlString.hasPrefix("cashu") {
            return true // Valid token format
        }
        
        // Validate URL format
        guard let url = URL(string: urlString),
              let scheme = url.scheme?.lowercased(),
              let host = url.host,
              !host.isEmpty else {
            return false
        }
        return scheme == "https" || scheme == "http"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                Spacer()

                // Icon
                Image(systemName: "building.columns")
                    .font(.system(size: 64))
                    .foregroundStyle(.secondary)

                // Title
                Text("Add a Mint")
                    .font(.title)

                Text("Enter a Cashu mint URL to get started")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                // URL input
                TextField("mint.example.com or paste Cashu token", text: $mintURL)
                    .textFieldStyle(.plain)
                    .font(.body)
                    .padding()
                    .background(.primary.opacity(0.05))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .onChange(of: mintURL) { _, newValue in
                        // Check if user pasted a Cashu token
                        checkForCashuToken(newValue)
                    }
                    .padding(.horizontal, 24)

                // Error message
                if let errorMessage {
                    Text(errorMessage)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .padding(.horizontal, 24)
                }

                Spacer()

                // Connect button
                if #available(iOS 26, *) {
                    Button {
                        connect()
                    } label: {
                        Group {
                            if isConnecting {
                                ProgressView()
                            } else {
                                Text("Connect")
                            }
                        }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(!isValidURL || isConnecting)
                    .opacity(!isValidURL ? 0.5 : 1)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                } else {
                    Button {
                        connect()
                    } label: {
                        Group {
                            if isConnecting {
                                ProgressView()
                                    .tint(.white)
                            } else {
                                Text("Connect")
                            }
                        }
                        .font(.headline)
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 56)
                        .background(isValidURL ? AnyShapeStyle(.primary) : AnyShapeStyle(.primary.opacity(0.3)))
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(!isValidURL || isConnecting)
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle("Setup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .fontWeight(.semibold)
                    }
                    .buttonStyle(NeutralButtonStyle())
                }
            }
            .alert("Trust New Mint?", isPresented: $showTokenConfirmation) {
                Button("Cancel", role: .cancel) {
                    detectedMintURL = nil
                    tokenAmount = nil
                }
                Button("Trust & Add") {
                    connectWithDetectedMint()
                }
            } message: {
                if let detectedMintURL, let tokenAmount {
                    Text("This Cashu token is from a different mint:\n\n\(detectedMintURL)\n\nToken amount: \(tokenAmount) ₿\n\nDo you want to trust and add this mint?")
                } else if let detectedMintURL {
                    Text("This Cashu token is from a different mint:\n\n\(detectedMintURL)\n\nDo you want to trust and add this mint?")
                }
            }
        }
    }

    // Check if the input is a Cashu token and extract mint URL
    private func checkForCashuToken(_ input: String) {
        let trimmed = input.trimmingCharacters(in: .whitespacesAndNewlines)
        
        // Check if it looks like a Cashu token
        guard trimmed.hasPrefix("cashuA") || trimmed.hasPrefix("cashu") else {
            return
        }
        
        // Try to parse the token to validate format
        do {
            let token = try Token.fromString(encodedToken: trimmed)
            
            // Cashu tokens are JSON-encoded. Try to decode the token string to extract mint URL
            // Cashu token format: cashuA<base64_json>
            let tokenPrefix = trimmed.hasPrefix("cashuA") ? "cashuA" : "cashu"
            let base64Part = String(trimmed.dropFirst(tokenPrefix.count))
            
            // Try to decode base64 and parse JSON
            if let data = Data(base64Encoded: base64Part),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tokenArray = json["token"] as? [[String: Any]],
               let firstToken = tokenArray.first,
               let extractedMintURL = firstToken["mint"] as? String {
                
                detectedMintURL = extractedMintURL
                
                // Calculate token amount from proofs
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
                tokenAmount = totalAmount
                
                // Check if this mint is different from current mint
                if let currentMint = wallet.mintURL, currentMint != extractedMintURL {
                    showTokenConfirmation = true
                } else {
                    // Same mint or no current mint, proceed directly
                    self.mintURL = extractedMintURL
                    connect()
                }
            } else {
                // Couldn't extract mint URL, but token is valid
                // User will need to add mint manually
                errorMessage = "Token detected. Please enter the mint URL manually."
            }
        } catch {
            // Not a valid token or parsing failed
            errorMessage = "Invalid Cashu token format"
        }
    }

    private func connect() {
        isConnecting = true
        errorMessage = nil

        Task {
            do {
                // Use normalized URL (with https:// prepended if needed)
                // Don't try to connect if it's still a Cashu token string
                let urlToConnect = normalizedURL
                if urlToConnect.hasPrefix("cashuA") || urlToConnect.hasPrefix("cashu") {
                    errorMessage = "Please extract the mint URL from the token first"
                    isConnecting = false
                    return
                }
                
                try await wallet.setMint(urlToConnect)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
            }
            isConnecting = false
        }
    }
    
    private func connectWithDetectedMint() {
        guard let detectedMintURL else { return }
        // Set the mint URL and clear the token string
        mintURL = detectedMintURL
        showTokenConfirmation = false
        connect()
    }
}

#Preview {
    MintSetupView()
        .environment(PreviewHelper.mockWalletManager)
}
