// Shared topic controls for the card editor, argument map and round details.

import SwiftUI
import UIKit

struct ColorGroupBadge: View {
    let group: ColorGroup

    var body: some View {
        let color = Color(hex: group.hex)
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 10, height: 10)
                .overlay(Circle().strokeBorder(Brand.line, lineWidth: 1))
            Text(group.displayName)
                .font(.inter(12, .bold))
                .foregroundStyle(Brand.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.15), in: Capsule())
        .overlay(Capsule().strokeBorder(color.opacity(0.35), lineWidth: 1))
    }
}

struct ColorGroupEditor: View {
    @Binding var groups: [ColorGroup]
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                ColorGroupFields(groups: $groups)
            }
            .navigationTitle("Edit color groups")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }
}

struct ColorGroupFields: View {
    @Binding var groups: [ColorGroup]

    var body: some View {
        ForEach(groups.indices, id: \.self) { index in
            HStack {
                TextField("Topic name", text: $groups[index].name)
                ColorPicker("Color for \(groups[index].displayName)",
                            selection: colorBinding($groups[index].hex), supportsOpacity: false)
                    .labelsHidden()
            }
        }
    }

    private func colorBinding(_ hex: Binding<UInt32>) -> Binding<Color> {
        Binding {
            Color(hex: hex.wrappedValue)
        } set: { color in
            var red: CGFloat = 0
            var green: CGFloat = 0
            var blue: CGFloat = 0
            var alpha: CGFloat = 0
            guard UIColor(color).getRed(&red, green: &green, blue: &blue, alpha: &alpha) else { return }
            func byte(_ component: CGFloat) -> UInt32 {
                UInt32((min(1, max(0, component)) * 255).rounded())
            }
            hex.wrappedValue = (byte(red) << 16) | (byte(green) << 8) | byte(blue)
        }
    }
}
