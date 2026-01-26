//
//  ContentView.swift
//  felt
//

import SwiftUI
import SwiftData

struct ContentView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var wallet: WalletManager?

    var body: some View {
        if let wallet = wallet {
            MainTabView()
                .environment(wallet)
        } else {
            ProgressView()
                .onAppear {
                    wallet = WalletManager(modelContext: modelContext)
                }
        }
    }
}

#Preview {
    ContentView()
}
