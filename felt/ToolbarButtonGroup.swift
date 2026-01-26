//
//  ToolbarButtonGroup.swift
//  felt
//

import SwiftUI

struct ToolbarButton: Identifiable, Equatable {
    let id: String
    let icon: String
    let color: Color?
    let action: () -> Void

    static func == (lhs: ToolbarButton, rhs: ToolbarButton) -> Bool {
        lhs.id == rhs.id && lhs.icon == rhs.icon && lhs.color == rhs.color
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
        VStack(spacing: 6) {
            ForEach(buttons) { button in
                toolbarButtonSimple(button)
            }
        }
        .padding(4)
        .background(.ultraThinMaterial, in: Capsule())
    }

    @ViewBuilder
    private func toolbarButtonSimple(_ button: ToolbarButton) -> some View {
        let isSelected = isButtonSelected(button)
        let iconColor: Color = {
            if let color = button.color {
                return isSelected ? color : .secondary
            }
            return isSelected ? .primary : .secondary
        }()

        Button {
            if let mappedValue = selectionMap[button.id] {
                selection = mappedValue
            }
            button.action()
        } label: {
            Image(systemName: button.icon)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(iconColor)
                .frame(width: 36, height: 36)
                .contentShape(Circle())
                .background {
                    if isSelected {
                        Circle().fill(.primary.opacity(0.25))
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
                    ToolbarButton(id: "scan", icon: "qrcode.viewfinder", color: nil, action: {}),
                    ToolbarButton(id: "mint", icon: "building.columns", color: nil, action: {}),
                    ToolbarButton(id: "settings", icon: "gearshape", color: nil, action: {})
                ])
            }
            .padding()

            Spacer()
        }
    }
}
