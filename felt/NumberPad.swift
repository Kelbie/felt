//
//  NumberPad.swift
//  felt
//

import SwiftUI

struct NumberPad: View {
    @Binding var amount: String

    private let columns = [
        GridItem(.flexible()),
        GridItem(.flexible()),
        GridItem(.flexible())
    ]

    private let keys: [[String]] = [
        ["1", "2", "3"],
        ["4", "5", "6"],
        ["7", "8", "9"],
        ["", "0", "delete"]
    ]

    var body: some View {
        VStack(spacing: 16) {
            ForEach(keys, id: \.self) { row in
                HStack(spacing: 0) {
                    ForEach(row, id: \.self) { key in
                        Button {
                            handleKey(key)
                        } label: {
                            keyLabel(for: key)
                                .frame(maxWidth: .infinity)
                                .frame(height: 64)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func keyLabel(for key: String) -> some View {
        if key == "delete" {
            Image(systemName: "delete.left")
                .font(.title2)
        } else {
            Text(key)
                .font(.title)
        }
    }

    private func handleKey(_ key: String) {
        switch key {
        case "delete":
            if !amount.isEmpty {
                amount.removeLast()
            }
        case "":
            // Empty key, do nothing
            break
        default:
            // Prevent leading zeros
            if amount == "0" {
                amount = key
            } else {
                // Limit to reasonable amount (prevent overflow)
                if amount.count < 12 {
                    amount += key
                }
            }
        }
    }
}

#Preview {
    NumberPad(amount: .constant(""))
}
