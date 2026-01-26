//
//  SettingsView.swift
//  felt
//

import SwiftUI
import SwiftData
import UIKit

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    @State private var showingRestore = false
    @State private var showingSeed = false
    @State private var showMintSetup = false

    var body: some View {
        NavigationStack {
            List {
                Section("Mints") {
                    NavigationLink("Manage Mints") {
                        MintListView(showMintSetup: $showMintSetup)
                            .environment(wallet)
                    }
                    if let mintURL = wallet.mintURL {
                        LabeledContent("Active Mint", value: mintURL)
                    }
                }

                Section("Wallet") {
                    LabeledContent("Balance", value: "₿ \(wallet.balance)")
                    NavigationLink("View Seed Phrase") {
                        SeedPhraseDetailView()
                            .environment(wallet)
                    }
                    NavigationLink("Restore from Seed Phrase") {
                        RestoreDetailView()
                            .environment(wallet)
                    }
                }

                Section("About") {
                    LabeledContent("Version", value: "1.0.0")
                }
            }
            .navigationTitle("Settings")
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
        }
        .fullScreenCover(isPresented: $showMintSetup) {
            MintSetupView()
        }
    }
}

// Navigation destination for Seed Phrase (uses back arrow automatically)
struct SeedPhraseDetailView: View {
    @Environment(WalletManager.self) private var wallet
    @State private var isRevealed = false
    @State private var copied = false

    private var mnemonic: String {
        wallet.activeMnemonic ?? ""
    }

    var body: some View {
        Form {
            Section {
                Text(isRevealed ? mnemonic : String(repeating: "• ", count: max(mnemonic.split(separator: " ").count, 12)).trimmingCharacters(in: .whitespaces))
                    .font(.system(size: 17, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } footer: {
                Text("Keep this seed phrase private. Anyone with it can access your funds.")
                    .font(.footnote)
            }

            Button(isRevealed ? "Hide Seed Phrase" : "Reveal Seed Phrase") {
                isRevealed.toggle()
            }
            .buttonStyle(PrimaryButtonStyle())

            Button(copied ? "Copied" : "Copy Seed Phrase") {
                guard !mnemonic.isEmpty else { return }
                UIPasteboard.general.string = mnemonic
                copied = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    copied = false
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(mnemonic.isEmpty)
        }
        .navigationTitle("Seed Phrase")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// Navigation destination for Restore (uses back arrow automatically)
struct RestoreDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    @State private var mnemonic = ""
    @State private var isRestoring = false
    @State private var error: String?

    var body: some View {
        Form {
            Section {
                TextField("12-word seed phrase", text: $mnemonic, axis: .vertical)
                    .font(.system(size: 17, design: .monospaced))
                    .lineLimit(3, reservesSpace: true)
                    .autocorrectionDisabled()
                    .autocapitalization(.none)
            } footer: {
                Text("Enter your 12-word mnemonic seed phrase separated by spaces.")
                    .font(.footnote)
            }

            if let error = error {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                }
            }

            Button {
                restore()
            } label: {
                if isRestoring {
                    ProgressView()
                } else {
                    Text("Restore Wallet")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(mnemonic.isEmpty || isRestoring)
        }
        .navigationTitle("Restore Wallet")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func restore() {
        let words = mnemonic.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }
        guard words.count == 12 else {
            error = "Seed phrase must be 12 words."
            return
        }

        isRestoring = true
        Task {
            do {
                try await wallet.restore(words: words)
                dismiss()
            } catch {
                self.error = error.localizedDescription
                isRestoring = false
            }
        }
    }
}

#Preview {
    SettingsView()
        .environment(PreviewHelper.mockWalletManager)
}
