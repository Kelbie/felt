//
//  MainTabView.swift
//  felt
//

import SwiftUI
import UIKit

struct MainTabView: View {
    @Environment(WalletManager.self) private var wallet
    @State private var selectedTab = 1

    init() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        let inactiveColor = UIColor.white.withAlphaComponent(0.55)
        appearance.stackedLayoutAppearance.normal.iconColor = inactiveColor
        appearance.inlineLayoutAppearance.normal.iconColor = inactiveColor
        appearance.compactInlineLayoutAppearance.normal.iconColor = inactiveColor
        appearance.stackedLayoutAppearance.selected.iconColor = .white
        appearance.inlineLayoutAppearance.selected.iconColor = .white
        appearance.compactInlineLayoutAppearance.selected.iconColor = .white
        UITabBar.appearance().standardAppearance = appearance
        if #available(iOS 15.0, *) {
            UITabBar.appearance().scrollEdgeAppearance = appearance
        }
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            ReceiveTabView()
                .tabItem {
                    Image(systemName: "arrow.down")
                }
                .tag(0)

            BalanceView()
                .tabItem {
                    Image(systemName: "bitcoinsign")
                }
                .tag(1)

            SendView()
                .tabItem {
                    Image(systemName: "arrow.up")
                }
                .tag(2)
        }
        .tint(.white)
    }
}

#Preview {
    MainTabView()
        .environment(PreviewHelper.mockWalletManager)
}
