import Foundation
import SwiftData
import CashuDevKit

@Model
final class Wallet {
    @Attribute(.unique)
    var id: UUID
    var mnemonic: String
    var active: Bool
    var dateCreated: Date
    
    @Relationship(deleteRule: .cascade, inverse: \Mint.wallet)
    var mints: [Mint]
    
    init(mnemonic: String, active: Bool = true) {
        self.id = UUID()
        self.mnemonic = mnemonic
        self.active = active
        self.dateCreated = Date()
        self.mints = []
    }
}

@Model
final class Mint {
    @Attribute(.unique)
    var id: UUID
    var url: String
    var active: Bool
    var dateAdded: Date
    
    var wallet: Wallet?
    
    @Relationship(deleteRule: .cascade, inverse: \Proof.mint)
    var proofs: [Proof]
    
    init(url: String, active: Bool = true) {
        self.id = UUID()
        self.url = url
        self.active = active
        self.dateAdded = Date()
        self.proofs = []
    }
}

@Model
final class Proof {
    @Attribute(.unique)
    var id: UUID
    var amount: UInt64
    var secret: String
    var C: String
    var keysetId: String
    var state: ProofState
    var dateCreated: Date
    
    var mint: Mint?
    
    init(amount: UInt64, secret: String, C: String, keysetId: String, state: ProofState = .valid) {
        self.id = UUID()
        self.amount = amount
        self.secret = secret
        self.C = C
        self.keysetId = keysetId
        self.state = state
        self.dateCreated = Date()
    }
}

enum ProofState: String, Codable {
    case valid
    case pending
    case spent
}

@Model
final class Transaction {
    @Attribute(.unique)
    var id: UUID
    var type: TransactionType
    var amount: UInt64
    var timestamp: Date
    var memo: String?
    var mintUrl: String?
    
    init(type: TransactionType, amount: UInt64, memo: String? = nil, mintUrl: String? = nil) {
        self.id = UUID()
        self.type = type
        self.amount = amount
        self.timestamp = Date()
        self.memo = memo
        self.mintUrl = mintUrl
    }
}

enum TransactionType: String, Codable {
    case sent
    case received
    case minted
    case melted
}

@Model
final class LightningInvoice {
    @Attribute(.unique)
    var id: UUID
    var paymentRequest: String
    var quoteId: String
    var amount: UInt64
    var createdAt: Date
    var expiresAt: Date
    var isPaid: Bool
    var mintUrl: String?
    
    init(paymentRequest: String, quoteId: String, amount: UInt64, expiresAt: Date, mintUrl: String? = nil) {
        self.id = UUID()
        self.paymentRequest = paymentRequest
        self.quoteId = quoteId
        self.amount = amount
        self.createdAt = Date()
        self.expiresAt = expiresAt
        self.isPaid = false
        self.mintUrl = mintUrl
    }
    
    var isExpired: Bool {
        Date() > expiresAt
    }
    
    var isActive: Bool {
        !isPaid && !isExpired
    }
    
    var timeRemaining: TimeInterval {
        max(0, expiresAt.timeIntervalSince(Date()))
    }
}
