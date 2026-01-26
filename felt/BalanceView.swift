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
    private let recentActivityRowHeight: CGFloat = 56
    private let recentActivityHeaderHeight: CGFloat = 28
    private let recentActivityFadeHeight: CGFloat = 180
    private let balanceSectionHeight: CGFloat = 180
    private let balanceTopPadding: CGFloat = 104

    var body: some View {
        NavigationStack {
            GeometryReader { proxy in
                List {
                // Balance section
                Section {
                    VStack(spacing: 8) {
                        Text("\(wallet.balance)")
                            .font(.system(size: 64, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())

                        Text("₿")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, balanceTopPadding)
                    .padding(.bottom, 24)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }

                // Add mint or transactions
                if !wallet.hasMint {
                    Section {
                        Button {
                            showMintSetup = true
                        } label: {
                            Label("Add Mint", systemImage: "plus.circle")
                        }
                        .listRowBackground(Color.clear)
                    }
                } else {
                    Color.clear
                        .frame(height: recentActivityTopSpacerHeight(availableHeight: proxy.size.height))
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)

                    // Recent transactions section
                    Section {
                        if wallet.transactions.isEmpty {
                            Text("No transactions yet")
                                .font(.subheadline)
                                .foregroundStyle(.tertiary)
                                .listRowBackground(Color.clear)
                        } else {
                            ForEach(visibleTransactions) { transaction in
                                TransactionRow(transaction: transaction)
                                    .frame(minHeight: recentActivityRowHeight)
                                    .listRowBackground(Color.clear)
                            }

                            if hasMoreTransactions {
                                Button("View all") {
                                    showAllTransactions = true
                                }
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .buttonStyle(.plain)
                                .frame(maxWidth: .infinity, alignment: .center)
                                .padding(.top, 2)
                                .listRowBackground(Color.clear)
                            }
                        }
                    } header: {
                        Text("Recent activity")
                            .textCase(nil)
                            .font(.headline)
                            .foregroundStyle(.primary)
                    }
                    .listRowSeparator(.hidden)

                    Color.clear
                        .frame(height: recentActivityFadeHeight)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .listSectionSeparator(.hidden)
            .scrollIndicators(.hidden)
            .overlay(alignment: .bottom) {
                LinearGradient(
                    colors: [
                        Color(uiColor: .systemBackground).opacity(0),
                        Color(uiColor: .systemBackground)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: recentActivityFadeHeight)
                .allowsHitTesting(false)
                .ignoresSafeArea(edges: .bottom)
            }
            .overlay(alignment: .top) {
                HStack(alignment: .top) {
                    topIconButton(systemName: "qrcode.viewfinder") {
                        showScanner = true
                    }
                    Spacer()
                    topIconButton(systemName: "gearshape") {
                        showSettings = true
                    }
                }
                .padding(.top, 8)
                .padding(.horizontal, 16)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    EmptyView()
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

    private func recentActivityTopSpacerHeight(availableHeight: CGFloat) -> CGFloat {
        let targetHeight = balanceSectionHeight
            + recentActivityHeaderHeight
            + (recentActivityRowHeight * 4)
            + recentActivityFadeHeight
        return max(0, availableHeight - targetHeight)
    }

    @ViewBuilder
    private func topIconButton(systemName: String, action: @escaping () -> Void) -> some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 0) {
                Button(action: action) {
                    Image(systemName: systemName)
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(.primary)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
                .padding(4)
                .glassEffect(.regular, in: .circle)
            }
        } else {
            Button(action: action) {
                Image(systemName: systemName)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
            }
            .buttonStyle(.plain)
            .padding(4)
            .background(.ultraThinMaterial, in: Circle())
        }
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
    @Query(sort: \Mint.dateAdded, order: .reverse) private var mints: [Mint]
    @Binding var showMintSetup: Bool

    var body: some View {
        NavigationStack {
            List {
                if mints.isEmpty {
                    Section {
                        Text("No mints yet")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Section("Mints") {
                        ForEach(mints) { mint in
                            Button {
                                Task {
                                    try? await wallet.setMint(mint.url)
                                }
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: mint.active ? "building.columns.fill" : "building.columns")
                                        .foregroundStyle(mint.active ? .primary : .secondary)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(mint.url)
                                            .font(.subheadline)
                                            .fontWeight(.medium)
                                        Text("₿ \(mintBalance(for: mint))")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    if mint.active {
                                        Image(systemName: "checkmark.circle.fill")
                                            .foregroundStyle(.green)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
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

    private func mintBalance(for mint: Mint) -> UInt64 {
        wallet.transactions.reduce(0) { total, transaction in
            guard transaction.mintUrl == mint.url else { return total }
            switch transaction.type {
            case .received, .minted:
                return total + transaction.amount
            case .sent, .melted:
                return total >= transaction.amount ? total - transaction.amount : 0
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
        .padding(.vertical, 2)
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
