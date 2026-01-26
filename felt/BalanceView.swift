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

    private let maxTransactionsToShow = 8
    private let initialVisibleTransactions = 4
    private let recentActivityRowHeight: CGFloat = 56
    private let recentActivityHeaderHeight: CGFloat = 36
    private let recentActivityFadeHeight: CGFloat = 180
    // Content above Recent Activity: top spacing (60) + balance area (40 + ~80 + 40 = 160)
    private let contentAboveRecentActivity: CGFloat = 220

    var body: some View {
        GeometryReader { geometry in
            let availableHeight = geometry.size.height
            
            ZStack {
                ScrollView {
                    VStack(spacing: 0) {
                        // Top spacing for icons
                        Color.clear
                            .frame(height: 60)
                        
                        // Balance - scrolls with content
                        HStack(spacing: 0) {
                            Text("₿")
                                .foregroundStyle(.secondary)
                            Text("\(wallet.balance)")
                                .monospacedDigit()
                                .contentTransition(.numericText())
                        }
                        .font(.system(size: 72, weight: .bold, design: .rounded))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 40)
                        .padding(.bottom, 40)

                        // Add mint or transactions
                        if !wallet.hasMint {
                            Color.clear
                                .frame(height: recentActivityTopSpacerHeight(availableHeight: availableHeight))
                            Button {
                                showMintSetup = true
                            } label: {
                                Label("Add Mint", systemImage: "plus.circle")
                            }
                            .padding(.top, 40)
                        } else {
                            // Dynamic spacer to push Recent Activity to bottom
                            // This ensures only 4 transactions are visible initially
                            Color.clear
                                .frame(height: recentActivityTopSpacerHeight(availableHeight: availableHeight))
                            
                            // Recent transactions section
                            VStack(alignment: .leading, spacing: 0) {
                                Text("Recent activity")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                    .textCase(nil)
                                    .padding(.horizontal, 20)
                                    .padding(.bottom, 8)

                                if wallet.transactions.isEmpty {
                                    Text("No transactions yet")
                                        .font(.subheadline)
                                        .foregroundStyle(.tertiary)
                                        .padding(.horizontal, 20)
                                        .padding(.vertical, 20)
                                } else {
                                    VStack(spacing: 0) {
                                        ForEach(visibleTransactions) { transaction in
                                            TransactionRow(transaction: transaction)
                                                .frame(minHeight: recentActivityRowHeight)
                                                .padding(.horizontal, 20)
                                        }

                                        if hasMoreTransactions {
                                            Button("View all") {
                                                showAllTransactions = true
                                            }
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                            .buttonStyle(.plain)
                                            .frame(maxWidth: .infinity, alignment: .center)
                                            .padding(.top, 8)
                                            .padding(.bottom, 16)
                                        }
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        
                        // Bottom spacing - matches fade height so content can scroll past gradient
                        Color.clear
                            .frame(height: recentActivityFadeHeight)
                    }
                }
                .scrollIndicators(.hidden)

                // Bottom gradient - positioned at screen edge
                VStack {
                    Spacer()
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
                }
                .ignoresSafeArea(edges: .bottom)

                // Top icon buttons - sticky
                VStack {
                    HStack {
                        // Scan button - top left
                        topIconButton(systemName: "qrcode.viewfinder") {
                            showScanner = true
                        }
                        
                        Spacer()
                        
                        // Settings button - top right
                        topIconButton(systemName: "gearshape") {
                            showSettings = true
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
                    
                    Spacer()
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

    /// Calculates the spacer height to position Recent Activity so only 4 transactions are visible initially.
    /// The remaining transactions are hidden behind the gradient until user scrolls.
    private func recentActivityTopSpacerHeight(availableHeight: CGFloat) -> CGFloat {
        // We want: contentAbove + spacer + header + 4 rows = availableHeight - fadeHeight
        // So: spacer = availableHeight - fadeHeight - contentAbove - header - (4 rows)
        let visibleContentHeight = recentActivityHeaderHeight 
            + (recentActivityRowHeight * CGFloat(initialVisibleTransactions))
        let spacer = availableHeight - recentActivityFadeHeight - contentAboveRecentActivity - visibleContentHeight
        return max(0, spacer)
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
                    NavigationLink {
                        MintSetupView()
                    } label: {
                        Label("Add Mint", systemImage: "plus.circle.fill")
                    }
                }
            }
            .navigationTitle("Mints")
            .navigationBarTitleDisplayMode(.inline)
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
