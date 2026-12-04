import SwiftUI

struct SettingsAboutLinksSection: View {
    var body: some View {
        Section {
            SettingsAboutRateRow()
            SettingsNavigationRow(title: "Acknowledgements", systemImage: "doc.text", route: .acknowledgements)
        } footer: {
            Text("Unspliced is a fork of opencast by Connor Larkin, open source under the MIT license.")
        }
    }
}
