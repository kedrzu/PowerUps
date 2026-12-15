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
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(
                    systemName: model.accessibility == .granted
                        ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                )
                .foregroundStyle(accessibilityColor)
                Text(accessibilityTitle)
                    .font(.callout)
                Spacer()
                if model.accessibility != .granted {
                    Button("Otwórz Ustawienia…") { model.onGrantAccessibility?() }
                }
            }
            if let hint = accessibilityHint {
                Text(hint)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var accessibilityTitle: String {
        switch model.accessibility {
        case .granted: return "Dostępność: uprawnienie nadane"
        case .missing: return "Dostępność: brak uprawnienia"
        case .notEffective: return "Dostępność: uprawnienie nie działa"
        }
    }

    private var accessibilityColor: Color {
        switch model.accessibility {
        case .granted: return .green
        case .missing: return .orange
        // Red, not amber: the user did everything right and it still fails.
        case .notEffective: return .red
        }
    }

    /// Both non-granted states share one way out. A switch already on in System
    /// Settings for an app that is not trusted means the stored grant belongs to
    /// an older signature of PowerUps, and only a fresh grant replaces it.
    private var accessibilityHint: String? {
        switch model.accessibility {
        case .granted:
            return nil
        case .missing:
            return "Jeśli PowerUps jest już włączony na liście, usuń go przyciskiem „−” i dodaj ponownie."
        case .notEffective:
            return """
                System zgłasza uprawnienie, ale go nie honoruje (zwykle po zmianie certyfikatu, którym \
                podpisano aplikację). Usuń PowerUps z listy Dostępność przyciskiem „−”, dodaj go \
                ponownie i uruchom PowerUps jeszcze raz.
                """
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
