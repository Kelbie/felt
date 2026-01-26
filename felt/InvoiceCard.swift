//
//  InvoiceCard.swift
//  felt
//

import SwiftUI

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

// MARK: - Flex Wrap Layout

struct FlexWrapLayout: Layout {
    let spacing: CGFloat

    init(spacing: CGFloat = 4) {
        self.spacing = spacing
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        return layout(sizes: sizes, in: proposal.width ?? 0).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let sizes = subviews.map { $0.sizeThatFits(.unspecified) }
        let offsets = layout(sizes: sizes, in: bounds.width).offsets

        for (offset, subview) in zip(offsets, subviews) {
            subview.place(at: CGPoint(x: bounds.minX + offset.x, y: bounds.minY + offset.y), proposal: .unspecified)
        }
    }

    private func layout(sizes: [CGSize], in width: CGFloat) -> (offsets: [CGPoint], size: CGSize) {
        var result: [CGPoint] = []
        var currentPosition: CGPoint = .zero
        var lineHeight: CGFloat = 0
        var maxX: CGFloat = 0

        for size in sizes {
            if currentPosition.x + size.width > width && currentPosition.x > 0 {
                currentPosition.x = 0
                currentPosition.y += lineHeight + spacing
                lineHeight = 0
            }

            result.append(currentPosition)
            currentPosition.x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            maxX = max(maxX, currentPosition.x - spacing)
        }

        let totalSize = CGSize(width: maxX, height: currentPosition.y + lineHeight)
        return (result, totalSize)
    }
}

// MARK: - Indexed Chunk Model

struct IndexedChunk: Hashable {
    let index: Int
    let chunk: String
    let isFirstOrLast: Bool
}

// MARK: - Expandable Invoice View

struct ExpandableInvoiceView: View {
    let invoice: String
    @Binding var isExpanded: Bool

    private let collapsedFontSize: CGFloat = 13
    private let expandedFontSize: CGFloat = 14

    private var chunks: [String] {
        invoice.chunked(into: 4)
    }

    private var indexedChunks: [IndexedChunk] {
        chunks.enumerated().map { index, chunk in
            let isFirstOrLast = index < 2 || index >= chunks.count - 2
            return IndexedChunk(index: index, chunk: chunk, isFirstOrLast: isFirstOrLast)
        }
    }

    var body: some View {
        Group {
            if isExpanded {
                expandedView
            } else {
                collapsedView
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                isExpanded.toggle()
            }
        }
    }

    @ViewBuilder
    private var collapsedView: some View {
        let firstChunks = chunks.prefix(2).joined(separator: " ")
        let lastChunks = chunks.suffix(2).joined(separator: " ")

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
        let spacing = expandedFontSize * 0.35

        FlexWrapLayout(spacing: spacing) {
            ForEach(indexedChunks, id: \.self) { indexedChunk in
                Text(indexedChunk.chunk)
                    .foregroundStyle(indexedChunk.isFirstOrLast ? .primary : .secondary)
                    .fontWeight(indexedChunk.isFirstOrLast ? .semibold : .regular)
                    .lineLimit(1)
                    .fixedSize()
            }
        }
        .font(.system(size: expandedFontSize, design: .monospaced))
    }
}

// MARK: - Invoice Card

struct InvoiceCard: View {
    let invoice: String
    @State private var isExpanded = false
    @State private var showingCopied = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ExpandableInvoiceView(invoice: invoice, isExpanded: $isExpanded)
                .frame(maxWidth: .infinity, alignment: .leading)

            copyButton
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var copyButton: some View {
        Button {
            UIPasteboard.general.string = invoice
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

// MARK: - Preview

#Preview {
    VStack(spacing: 20) {
        InvoiceCard(invoice: "lnbc1500n1pn4gk7app5qqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqqqsyqcyq5rqwzqfqypqdpl2pkx2ctnv5sxxmmwwd5kgetjypeh2ursdae8g6twvus8g6rfwvs8qun0dfjkxaq")

        InvoiceCard(invoice: "lnbc100n1pshort")
    }
    .padding()
    .background(Color.black)
}
