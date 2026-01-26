import Foundation
import SwiftData

@MainActor
enum PreviewHelper {
    static let container: ModelContainer = {
        let schema = Schema([
            Wallet.self,
            Mint.self,
            Proof.self,
            Transaction.self
        ])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        return try! ModelContainer(for: schema, configurations: [configuration])
    }()
    
    static var mockWalletManager: WalletManager {
        WalletManager(modelContext: container.mainContext)
    }
}
