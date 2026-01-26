//
//  ToolbarButtonGroup.swift
//  felt
//

import SwiftUI

struct ToolbarButton: Identifiable, Equatable {
    let id: String
    let icon: String
    let action: () -> Void

    static func == (lhs: ToolbarButton, rhs: ToolbarButton) -> Bool {
        lhs.id == rhs.id && lhs.icon == rhs.icon
    }
}

struct ToolbarButtonGroup<SelectionValue: Hashable>: View {
    let buttons: [ToolbarButton]
    @Binding var selection: SelectionValue?
    let selectionMap: [String: SelectionValue]
    @Namespace private var toolbarNamespace

    init(
        buttons: [ToolbarButton],
        selection: Binding<SelectionValue?> = .constant(nil),
        selectionMap: [String: SelectionValue] = [:]
    ) {
        self.buttons = buttons
        self._selection = selection
        self.selectionMap = selectionMap
    }

    var body: some View {
        if #available(iOS 26, *) {
            GlassEffectContainer(spacing: 8) {
                VStack(spacing: 8) {
                    ForEach(buttons) { button in
                        toolbarButtoniOS26(button)
                    }
                }
                .padding(4)
                .glassEffect(.regular, in: .capsule)
            }
        } else {
            VStack(spacing: 8) {
                ForEach(buttons) { button in
                    toolbarButtonLegacy(button)
                }
            }
            .padding(4)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    @available(iOS 26, *)
    @ViewBuilder
    private func toolbarButtoniOS26(_ button: ToolbarButton) -> some View {
        let isSelected = isButtonSelected(button)

        Button {
            if let mappedValue = selectionMap[button.id] {
                withAnimation(.smooth(duration: 0.2)) {
                    selection = mappedValue
                }
            }
            button.action()
        } label: {
            Image(systemName: button.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 38, height: 38)
                .contentShape(Circle())
                .background {
                    if isSelected {
                        Circle()
                            .fill(.clear)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .matchedGeometryEffect(id: "toolbarSelection", in: toolbarNamespace)
                    }
                }
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: isSelected)
    }

    @ViewBuilder
    private func toolbarButtonLegacy(_ button: ToolbarButton) -> some View {
        let isSelected = isButtonSelected(button)

        Button {
            if let mappedValue = selectionMap[button.id] {
                withAnimation(.smooth(duration: 0.2)) {
                    selection = mappedValue
                }
            }
            button.action()
        } label: {
            Image(systemName: button.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 34, height: 34)
                .contentShape(Circle())
                .background {
                    if isSelected {
                        Circle().fill(.primary.opacity(0.18))
                    }
                }
        }
        .buttonStyle(.plain)
    }

    private func isButtonSelected(_ button: ToolbarButton) -> Bool {
        guard let selection = selection,
              let mappedValue = selectionMap[button.id] else {
            return false
        }
        return selection == mappedValue
    }
}

// Convenience initializer for non-selectable toolbar
extension ToolbarButtonGroup where SelectionValue == String {
    init(buttons: [ToolbarButton]) {
        self.buttons = buttons
        self._selection = .constant(nil)
        self.selectionMap = [:]
    }
}

#Preview {
    ZStack {
        Color.black.ignoresSafeArea()

        VStack {
            HStack {
                Spacer()
                ToolbarButtonGroup(buttons: [
                    ToolbarButton(id: "scan", icon: "qrcode.viewfinder", action: {}),
                    ToolbarButton(id: "mint", icon: "building.columns", action: {}),
                    ToolbarButton(id: "settings", icon: "gearshape", action: {})
                ])
            }
            .padding()

            Spacer()
        }
    }
}
