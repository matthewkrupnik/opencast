import SwiftUI

struct SettingsSiriSection: View {
    var body: some View {
        Section {
            Label("“Play Security Now in Unspliced”", systemImage: "play.fill")
            Label("“Resume my podcast in Unspliced”", systemImage: "arrow.counterclockwise")
            Label("“Play at double speed in Unspliced”", systemImage: "gauge.with.dots.needle.67percent")
        } header: {
            Text("Siri")
        } footer: {
            VStack(alignment: .leading, spacing: 2) {
                Text("Include “in Unspliced” so Siri knows which podcast app to use.")
                HelpFooterLink(title: "More Siri phrases", topicID: HelpTopicID.siri)
            }
        }
    }
}
