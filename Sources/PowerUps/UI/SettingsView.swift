import SwiftUI

enum SettingsMetrics {
    static let windowWidth: CGFloat = 460
}

/// The list of power-ups, one row each, and the two facts that apply to all of
/// them: whether the system trusts this app, and whether it starts with the Mac.
struct SettingsView: View {

    @Bindable var model: PowerUpsViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("PowerUps")
                .font(.title2.weight(.semibold))

            VStack(alignment: .leading, spacing: 14) {
                ForEach(model.rows) { row in
                    PowerUpRowView(row: row) { isOn in
                        model.onToggle?(row.id, isOn)
                    }
                }
            }

            Divider()

            accessibility

            Toggle(
                "Uruchamiaj przy logowaniu",
                isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.onLaunchAtLoginChanged?($0) }))
        }
        .padding(24)
        .frame(width: SettingsMetrics.windowWidth, alignment: .leading)
    }

    /// Permanently visible, granted or not. Every app in this category answers
    /// the same support question all day, and answering it in place costs one row.
    private var accessibility: some View {
        HStack(spacing: 8) {
            Image(
                systemName: model.isAccessibilityTrusted
                    ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
            )
            .foregroundStyle(model.isAccessibilityTrusted ? Color.green : Color.orange)
            Text(
                model.isAccessibilityTrusted
                    ? "Dostępność: uprawnienie nadane"
                    : "Dostępność: brak uprawnienia"
            )
            .font(.callout)
            Spacer()
            if !model.isAccessibilityTrusted {
                Button("Otwórz Ustawienia…") { model.onGrantAccessibility?() }
            }
        }
    }
}

private struct PowerUpRowView: View {

    let row: PowerUpRow
    let onToggle: (Bool) -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(row.title)
                Text(row.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let note = row.note {
                    Text(note)
                        .font(.callout)
                        // Amber rather than red: an ungranted permission is a
                        // step the user has not taken yet, not a failure.
                        .foregroundStyle(row.isBlocked ? Color.orange : Color.secondary)
                }
            }
            Spacer(minLength: 12)
            Toggle("", isOn: Binding(get: { row.isEnabled }, set: onToggle))
                .labelsHidden()
                .toggleStyle(.switch)
                .disabled(isPermanentlyUnsupported)
        }
    }

    /// A missing permission still lets the switch move — that is how the user
    /// asks for it. Something the system simply does not offer does not.
    private var isPermanentlyUnsupported: Bool {
        if case .unsupported = row.availability { return true }
        return false
    }
}
