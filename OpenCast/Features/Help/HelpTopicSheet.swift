import SwiftUI

struct HelpTopicSheet: View {
    @Environment(\.dismiss) private var dismiss

    let topicID: String

    var body: some View {
        NavigationStack {
            HelpTopicView(topicID: topicID)
                .withOpenCastDestinations()
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done", action: dismiss.callAsFunction)
                    }
                }
        }
    }
}
