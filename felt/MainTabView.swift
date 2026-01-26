//
//  MainTabView.swift
//  felt
//

import SwiftUI

struct MainTabView: View {
    @Environment(WalletManager.self) private var wallet
    @State private var selectedTab = 1

    var body: some View {
        TabView(selection: $selectedTab) {
            ReceiveTabView()
                .tabItem {
                    Image(systemName: "arrow.down")
                    Text("Receive")
                }
                .tag(0)

            BalanceView()
                .tabItem {
                    Image(systemName: "house.fill")
                    Text("Home")
                }
                .tag(1)

            SendView()
                .tabItem {
                    Image(systemName: "arrow.up")
                    Text("Send")
                }
                .tag(2)
        }
    }
}

#Preview {
    MainTabView()
        .environment(PreviewHelper.mockWalletManager)
}
