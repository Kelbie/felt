//
//  WalletManager.swift
//  felt
//

import SwiftUI
import Observation
import CashuDevKit
import SwiftData

@Observable
@MainActor
final class WalletManager {
    var mintURL: String?
    var balance: UInt64 = 0
    var isLoading = false
    var error: String?
    
    private var modelContext: ModelContext
    private var activeCDKWallet: CashuDevKit.Wallet?
    
    var hasMint: Bool {
        activeCDKWallet != nil
    }

    var transactions: [Transaction] {
        let descriptor = FetchDescriptor<Transaction>(sortBy: [SortDescriptor(\.timestamp, order: .reverse)])
        return (try? modelContext.fetch(descriptor)) ?? []
    }
    
    var lightningInvoices: [LightningInvoice] {
        let descriptor = FetchDescriptor<LightningInvoice>(sortBy: [SortDescriptor(\.createdAt, order: .reverse)])
        return (try? modelContext.fetch(descriptor)) ?? []
    }

    var activeMnemonic: String? {
        let descriptor = FetchDescriptor<Wallet>(predicate: #Predicate { $0.active })
        return (try? modelContext.fetch(descriptor).first?.mnemonic)
    }
    
    private var walletDatabasePath: String {
        let documentsPath = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let walletPath = documentsPath.appendingPathComponent("felt_wallet")
        try? FileManager.default.createDirectory(at: walletPath, withIntermediateDirectories: true)
        return walletPath.appendingPathComponent("wallet_cdk.db").path
    }

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        
        // Initial setup
        Task {
            await initializeWallet()
        }
    }

    private func initializeWallet() async {
        let descriptor = FetchDescriptor<Wallet>(predicate: #Predicate { $0.active })
        do {
            let wallets = try modelContext.fetch(descriptor)
            if let activeWallet = wallets.first {
                // If we have an active wallet, try to load its last used mint
                if let lastMint = activeWallet.mints.first(where: { $0.active }) {
                    try? await setMint(lastMint.url)
                }
            } else {
                // Create a new wallet if none exists
                let mnemonic = try generateMnemonic()
                let newWallet = Wallet(mnemonic: mnemonic)
                modelContext.insert(newWallet)
                try modelContext.save()
            }
        } catch {
            self.error = "Failed to initialize wallet: \(error.localizedDescription)"
        }
    }

    func setMint(_ url: String) async throws {
        isLoading = true
        error = nil
        defer { isLoading = false }

        do {
            let descriptor = FetchDescriptor<Wallet>(predicate: #Predicate { $0.active })
            guard let activeWallet = try modelContext.fetch(descriptor).first else {
                throw WalletError.noWallet
            }

            // Create/Update Mint model
            let mint: Mint
            if let existingMint = activeWallet.mints.first(where: { $0.url == url }) {
                mint = existingMint
                mint.active = true
            } else {
                mint = Mint(url: url)
                mint.wallet = activeWallet
                modelContext.insert(mint)
            }
            
            // Deactivate other mints for this view session (simplified multi-mint)
            activeWallet.mints.forEach { if $0.url != url { $0.active = false } }
            
            // Initialize CDK Wallet
            let db = try WalletSqliteDatabase(filePath: walletDatabasePath)
            let config = WalletConfig(targetProofCount: nil)
            
            activeCDKWallet = try CashuDevKit.Wallet(
                mintUrl: url,
                unit: CurrencyUnit.sat,
                mnemonic: activeWallet.mnemonic,
                db: db,
                config: config
            )

            mintURL = url
            try modelContext.save()
            await updateBalance()
        } catch {
            self.error = error.localizedDescription
            throw error
        }
    }

    func updateBalance() async {
        guard let activeCDKWallet else { return }
        do {
            balance = try await activeCDKWallet.totalBalance().value
        } catch {
            self.error = error.localizedDescription
        }
    }

    func createMintQuote(amount: UInt64) async throws -> MintQuote {
        guard let activeCDKWallet else { throw WalletError.noWallet }
        isLoading = true
        defer { isLoading = false }
        
        let quote = try await activeCDKWallet.mintQuote(amount: Amount(value: amount), description: nil)
        
        // Save invoice to history - default 1 hour expiry
        let expiresAt = Date().addingTimeInterval(3600)
        let invoice = LightningInvoice(
            paymentRequest: quote.request,
            quoteId: quote.id,
            amount: amount,
            expiresAt: expiresAt,
            mintUrl: mintURL
        )
        modelContext.insert(invoice)
        try? modelContext.save()
        
        return quote
    }

    func checkMintQuoteAndMint(quoteId: String) async throws {
        guard let activeCDKWallet else { throw WalletError.noWallet }
        isLoading = true
        defer { isLoading = false }

        do {
            let mintedProofs = try await activeCDKWallet.mint(
                quoteId: quoteId,
                amountSplitTarget: SplitTarget.none,
                spendingConditions: nil
            )
            
            let totalAmount = mintedProofs.reduce(0) { $0 + $1.amount.value }
            await updateBalance()
            
            // Mark invoice as paid
            markInvoiceAsPaid(quoteId: quoteId)
            
            addTransaction(type: .minted, amount: totalAmount, memo: "Minted via Lightning")
        } catch {
            self.error = error.localizedDescription
            throw error
        }
    }
    
    private func markInvoiceAsPaid(quoteId: String) {
        let descriptor = FetchDescriptor<LightningInvoice>(predicate: #Predicate { $0.quoteId == quoteId })
        if let invoice = try? modelContext.fetch(descriptor).first {
            invoice.isPaid = true
            try? modelContext.save()
        }
    }

    func send(amount: UInt64) async throws -> String {
        guard let activeCDKWallet else { throw WalletError.noWallet }
        isLoading = true
        defer { isLoading = false }

        do {
            let sendOptions = SendOptions(
                memo: nil,
                conditions: nil,
                amountSplitTarget: SplitTarget.none,
                sendKind: SendKind.onlineExact,
                includeFee: true,
                maxProofs: nil,
                metadata: [:]
            )

            let preparedSend = try await activeCDKWallet.prepareSend(
                amount: Amount(value: amount),
                options: sendOptions
            )

            let token = try await preparedSend.confirm(memo: nil)
            await updateBalance()
            
            addTransaction(type: .sent, amount: amount, memo: "Sent ecash token")
            return token.encode()
        } catch {
            self.error = error.localizedDescription
            throw error
        }
    }

    func receiveToken(_ tokenString: String) async throws {
        guard let activeCDKWallet else { throw WalletError.noWallet }
        isLoading = true
        defer { isLoading = false }

        do {
            let token = try Token.fromString(encodedToken: tokenString)
            let receiveOptions = ReceiveOptions(
                amountSplitTarget: SplitTarget.none,
                p2pkSigningKeys: [],
                preimages: [],
                metadata: [:]
            )

            let balanceBefore = balance
            _ = try await activeCDKWallet.receive(token: token, options: receiveOptions)
            await updateBalance()
            
            let totalAmount = balance > balanceBefore ? balance - balanceBefore : 0
            if totalAmount > 0 {
                addTransaction(type: .received, amount: totalAmount, memo: "Received ecash token")
            }
        } catch {
            self.error = error.localizedDescription
            throw error
        }
    }

    func melt(invoice: String) async throws {
        guard let activeCDKWallet else { throw WalletError.noWallet }
        isLoading = true
        defer { isLoading = false }

        do {
            let quote = try await activeCDKWallet.meltQuote(
                request: invoice,
                options: nil
            )
            _ = try await activeCDKWallet.melt(quoteId: quote.id)
            await updateBalance()

            addTransaction(type: .melted, amount: quote.amount.value, memo: "Paid Lightning invoice")
        } catch {
            self.error = error.localizedDescription
            throw error
        }
    }

    func restore(words: [String]) async throws {
        isLoading = true
        defer { isLoading = false }
        
        let mnemonic = words.joined(separator: " ")
        // logic for restoration would go here, utilizing CDK's restore capabilities
        // macadamia does this by iterating mints and calling restore.
        // For CDK, we'd need to re-initialize the wallet with this mnemonic.
        
        let newWallet = Wallet(mnemonic: mnemonic)
        modelContext.insert(newWallet)
        
        // Deactivate old wallets
        let descriptor = FetchDescriptor<Wallet>()
        let allWallets = try modelContext.fetch(descriptor)
        allWallets.forEach { if $0.id != newWallet.id { $0.active = false } }
        
        try modelContext.save()
        
        // Attempt to restore from current mint if available
        if let currentURL = mintURL {
            try await setMint(currentURL)
            // CDK restore logic would be called here if available in the Swift bindings
        }
    }

    private func addTransaction(type: TransactionType, amount: UInt64, memo: String?) {
        let transaction = Transaction(type: type, amount: amount, memo: memo, mintUrl: mintURL)
        modelContext.insert(transaction)
        try? modelContext.save()
    }
}

enum WalletError: LocalizedError {
    case noWallet

    var errorDescription: String? {
        switch self {
        case .noWallet:
            return "No wallet configured. Please add a mint first."
        }
    }
}
