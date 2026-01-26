//
//  feltApp.swift
//  felt
//
//  Created by Erik on 2026-01-24.
//

import SwiftUI
import SwiftData

@main
struct feltApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(for: [Wallet.self, Mint.self, Proof.self, Transaction.self, LightningInvoice.self])
    }
}
