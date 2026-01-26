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
                }
                .tag(0)

            BalanceView()
                .tabItem {
                    Image(systemName: "house.fill")
                }
                .tag(1)

            SendView()
                .tabItem {
                    Image(systemName: "arrow.up")
                }
                .tag(2)
        }
    }
}

#Preview {
    MainTabView()
        .environment(PreviewHelper.mockWalletManager)
}
