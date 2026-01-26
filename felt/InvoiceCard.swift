//
//  InvoiceCard.swift
//  felt
//

import SwiftUI
import UIKit

// MARK: - String Extension for Chunking

extension String {
    func chunked(into size: Int) -> [String] {
        var result: [String] = []
        var index = 0

        while index < self.count {
            let start = self.index(self.startIndex, offsetBy: index)
            let remainingCount = self.count - index

            if remainingCount >= size {
                let end = self.index(start, offsetBy: size)
                result.append(String(self[start..<end]))
                index += size
            } else {
                let end = self.index(start, offsetBy: remainingCount)
                result.append(String(self[start..<end]))
                break
            }
        }

        return result
    }
}

// MARK: - Expandable Text View (Generic for invoices, tokens, addresses)

struct ExpandablePaymentText: View {
    let text: String
    @Binding var isExpanded: Bool

    private let collapsedFontSize: CGFloat = 12
    private let expandedFontSize: CGFloat = 15

    private var chunks: [String] {
        text.chunked(into: 4)
    }
    
    // For short text (like lightning addresses), don't use expandable view
    private var isShortText: Bool {
        text.count < 40
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if isShortText {
                // Short text - just display it
                Text(text)
                    .font(.system(size: collapsedFontSize, design: .monospaced))
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            } else if isExpanded {
                expandedView
            } else {
                collapsedView
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard !isShortText else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
        }
    }

    @ViewBuilder
    private var collapsedView: some View {
        // Collapsed: first 3 chunks ... last 3 chunks (single line)
        let firstChunks = chunks.prefix(3).joined(separator: " ")
        let lastChunks = chunks.suffix(3).joined(separator: " ")

        HStack(spacing: 4) {
            Text(firstChunks)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)

            Text("...")
                .foregroundStyle(.tertiary)

            Text(lastChunks)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
        }
        .font(.system(size: collapsedFontSize, design: .monospaced))
        .lineLimit(1)
    }

    @ViewBuilder
    private var expandedView: some View {
        // Expanded: first 5 chunks ... last 5 chunks (wrapped to two lines)
        let firstChunks = Array(chunks.prefix(5))
        let lastChunks = Array(chunks.suffix(5))

        VStack(alignment: .leading, spacing: 8) {
            // First line: first 5 chunks + ellipsis
            HStack(spacing: 5) {
                ForEach(Array(firstChunks.enumerated()), id: \.offset) { index, chunk in
                    Text(chunk)
                        .fontWeight(index < 3 ? .semibold : .regular)
                        .foregroundStyle(index < 3 ? .primary : .secondary)
                }
                Text("...")
                    .foregroundStyle(.tertiary)
            }

            // Second line: last 5 chunks
            HStack(spacing: 5) {
                ForEach(Array(lastChunks.enumerated()), id: \.offset) { index, chunk in
                    let isLast = index >= lastChunks.count - 3
                    Text(chunk)
                        .fontWeight(isLast ? .semibold : .regular)
                        .foregroundStyle(isLast ? .primary : .secondary)
                }
            }
        }
        .font(.system(size: expandedFontSize, design: .monospaced))
    }
}

// MARK: - Legacy Expandable Invoice View (for backward compatibility)

struct ExpandableInvoiceView: View {
    let invoice: String
    @Binding var isExpanded: Bool

    var body: some View {
        ExpandablePaymentText(text: invoice, isExpanded: $isExpanded)
    }
}

// MARK: - Generic Payment Card (for invoices, tokens, addresses)

struct PaymentCard: View {
    let text: String
    var showCopyButton: Bool = true
    @State private var isExpanded = false
    @State private var showingCopied = false

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            ExpandablePaymentText(text: text, isExpanded: $isExpanded)
                .frame(maxWidth: .infinity, alignment: .leading)

            if showCopyButton {
                copyButton
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var copyButton: some View {
        Button {
            UIPasteboard.general.string = text
            withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                showingCopied = true
            }

            Task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                    showingCopied = false
                }
            }
        } label: {
            Image(systemName: showingCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(showingCopied ? .green : .secondary)
                .frame(width: 32, height: 32)
                .contentTransition(.symbolEffect(.replace))
                .scaleEffect(showingCopied ? 1.1 : 1.0)
        }
        .buttonStyle(.plain)
        .background(.primary.opacity(0.08), in: Circle())
    }
}

// MARK: - Invoice Card (Legacy, uses PaymentCard)

struct InvoiceCard: View {
    let invoice: String

    var body: some View {
        PaymentCard(text: invoice)
    }
}

// MARK: - Token Card (uses PaymentCard)

struct TokenCard: View {
    let token: String

    var body: some View {
        PaymentCard(text: token)
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        InvoiceCard(invoice: "lnbc1500n1pn4gk7app5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpl2pkx2ctnv5sxxmmwwd5kgetjypeh2ursdae8g6twvus8g6rfwvs8qun0dfjkxaq")

        InvoiceCard(invoice: "lnbc100n1pshort")
        
        PaymentCard(text: "user@getalby.com")
        
        TokenCard(token: "cashuAeyJ0b2tlbiI6W3sibWludCI6Imh0dHBz")
    }
    .padding()
    .background(Color.black)
}
