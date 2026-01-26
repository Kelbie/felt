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
            GlassEffectContainer(spacing: 0) {
                VStack(spacing: 0) {
                    ForEach(buttons) { button in
                        toolbarButtoniOS26(button)
                    }
                }
                .padding(6)
                .glassEffect(.regular, in: .capsule)
            }
        } else {
            VStack(spacing: 0) {
                ForEach(buttons) { button in
                    toolbarButtonLegacy(button)
                }
            }
            .padding(6)
            .background(.ultraThinMaterial, in: Capsule())
        }
    }

    @available(iOS 26, *)
    @ViewBuilder
    private func toolbarButtoniOS26(_ button: ToolbarButton) -> some View {
        let isSelected = isButtonSelected(button)

        Button {
            if let mappedValue = selectionMap[button.id] {
                withAnimation(.snappy(duration: 0.3)) {
                    selection = mappedValue
                }
            }
            button.action()
        } label: {
            Image(systemName: button.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
                .background {
                    if isSelected {
                        Circle()
                            .fill(.clear)
                            .glassEffect(.regular.interactive(), in: .circle)
                            .glassEffectID("toolbarSelection", in: toolbarNamespace)
                    }
                }
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func toolbarButtonLegacy(_ button: ToolbarButton) -> some View {
        let isSelected = isButtonSelected(button)

        Button {
            if let mappedValue = selectionMap[button.id] {
                withAnimation(.snappy(duration: 0.3)) {
                    selection = mappedValue
                }
            }
            button.action()
        } label: {
            Image(systemName: button.icon)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 40, height: 40)
                .contentShape(Rectangle())
                .background {
                    if isSelected {
                        Circle()
                            .fill(.primary.opacity(0.15))
                            .matchedGeometryEffect(id: "toolbarSelection", in: toolbarNamespace)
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
