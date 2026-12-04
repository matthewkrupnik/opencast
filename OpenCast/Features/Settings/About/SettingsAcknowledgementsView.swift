import SwiftUI

struct SettingsAcknowledgementsView: View {
    var body: some View {
        Form {
            Section {
                ForEach(Acknowledgement.all) { acknowledgement in
                    NavigationLink(value: AppRoute.settings(.acknowledgement(id: acknowledgement.id))) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(acknowledgement.name)
                            Text(acknowledgement.detail)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .accessibilityIdentifier("Acknowledgement Row \(acknowledgement.id)")
                }
            } footer: {
                Text("Unspliced includes the open-source work above. Tap one to read its license.")
            }
        }
        .settingsSubscreen(title: "Acknowledgements")
    }
}

struct SettingsAcknowledgementView: View {
    let id: String

    private var acknowledgement: Acknowledgement? {
        Acknowledgement.named(id)
    }

    var body: some View {
        ScrollView {
            Text(acknowledgement?.licenseText ?? "This license text isn't available.")
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
        }
        .settingsSubscreen(title: acknowledgement?.name ?? "License")
    }
}

#Preview {
    NavigationStack {
        SettingsAcknowledgementsView()
    }
}
