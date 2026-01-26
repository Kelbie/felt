//
//  BalanceView.swift
//  felt
//

import SwiftUI
import SwiftData

struct BalanceView: View {
    @Environment(WalletManager.self) private var wallet
    @State private var showMintSetup = false
    @State private var showSettings = false
    @State private var showScanner = false
    @State private var showMintList = false
    @State private var showAllTransactions = false

    private let maxTransactionsToShow = 6

    var body: some View {
        NavigationStack {
            List {
                // Balance section
                Section {
                    VStack(spacing: 8) {
                        Text("\(wallet.balance)")
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        Text("sats")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                    .listRowBackground(Color.clear)
                }

                // Add mint or transactions
                if !wallet.hasMint {
                    Section {
                        Button {
                            showMintSetup = true
                        } label: {
                            Label("Add Mint", systemImage: "plus.circle")
                        }
                    }
                } else {
                    // Recent transactions section
                    Section("Recent activity") {
                        if wallet.transactions.isEmpty {
                            Text("No transactions yet")
                                .font(.subheadline)
                                .foregroundStyle(.tertiary)
                        } else {
                            ForEach(visibleTransactions) { transaction in
                                TransactionRow(transaction: transaction)
                            }

                            if hasMoreTransactions {
                                Button("View all") {
                                    showAllTransactions = true
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showScanner = true
                    } label: {
                        Image(systemName: "qrcode.viewfinder")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 16) {
                        Button {
                            showMintList = true
                        } label: {
                            Image(systemName: "building.columns")
                        }
                        Button {
                            showSettings = true
                        } label: {
                            Image(systemName: "gearshape")
                        }
                    }
                }
            }
        }
        .fullScreenCover(isPresented: $showMintSetup) {
            MintSetupView()
        }
        .fullScreenCover(isPresented: $showSettings) {
            SettingsView()
        }
        .sheet(isPresented: $showScanner) {
            ScannerView()
        }
        .fullScreenCover(isPresented: $showMintList) {
            MintListView(showMintSetup: $showMintSetup)
        }
        .fullScreenCover(isPresented: $showAllTransactions) {
            AllTransactionsView()
        }
    }

    private var visibleTransactions: [Transaction] {
        Array(wallet.transactions.prefix(maxTransactionsToShow))
    }

    private var hasMoreTransactions: Bool {
        wallet.transactions.count > maxTransactionsToShow
    }
}

// Button styles
struct NeutralButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.isPressed ? (colorScheme == .dark ? .white : .black) : .secondary)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(configuration.isPressed ? (colorScheme == .dark ? .white : .black) : .primary)
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(.easeInOut(duration: 0.1), value: configuration.isPressed)
    }
}

typealias InvertedButtonStyle = NeutralButtonStyle

struct MintListView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet
    @Binding var showMintSetup: Bool

    var body: some View {
        NavigationStack {
            List {
                if wallet.hasMint, let mintURL = wallet.mintURL {
                    Section("Connected Mint") {
                        HStack {
                            Image(systemName: "building.columns.fill")
                            VStack(alignment: .leading, spacing: 4) {
                                Text(mintURL)
                                    .font(.subheadline)
                                    .fontWeight(.medium)
                                Text("₿ \(wallet.balance)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }

                Section {
                    Button {
                        dismiss()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                            showMintSetup = true
                        }
                    } label: {
                        Label("Add Mint", systemImage: "plus.circle.fill")
                    }
                }
            }
            .navigationTitle("Mints")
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
        }
    }
}

struct AllTransactionsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WalletManager.self) private var wallet

    var body: some View {
        NavigationStack {
            List {
                ForEach(wallet.transactions) { transaction in
                    TransactionRow(transaction: transaction)
                }
            }
            .listStyle(.plain)
            .navigationTitle("All Transactions")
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
        }
    }
}

struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(.secondary.opacity(0.2))
                .frame(width: 44, height: 44)
                .overlay {
                    Image(systemName: transactionIcon)
                        .foregroundStyle(.secondary)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(transactionTypeText)
                    .font(.subheadline)
                    .fontWeight(.medium)

                Text(transaction.timestamp, style: .relative)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Text("\(amountPrefix)₿\(transaction.amount)")
                .font(.subheadline)
                .fontWeight(.semibold)
        }
        .padding(.vertical, 4)
    }

    private var transactionIcon: String {
        switch transaction.type {
        case .sent: return "arrow.up"
        case .received, .minted: return "arrow.down"
        case .melted: return "bolt"
        }
    }

    private var transactionTypeText: String {
        switch transaction.type {
        case .sent: return "Sent"
        case .received, .minted: return "Received"
        case .melted: return "Paid"
        }
    }

    private var amountPrefix: String {
        (transaction.type == .sent || transaction.type == .melted) ? "-" : "+"
    }
}

#Preview {
    BalanceView()
        .environment(PreviewHelper.mockWalletManager)
}
