import SwiftUI

struct SettingsSyncReuploadSection: View {
    @Environment(OpenCastAppModel.self) private var appModel
    @Environment(\.modelContext) private var modelContext

    @State private var isConfirming = false
    @State private var startErrorMessage: String?

    private var reupload: ICloudReuploadStore {
        appModel.iCloudReupload
    }

    var body: some View {
        Section {
            Button("Replace iCloud Data", systemImage: "icloud.and.arrow.up") {
                isConfirming = true
            }
            .disabled(reupload.isRunning || appModel.syncStatus.accountStatus != .available)

            status

            if let message = startErrorMessage ?? reupload.lastErrorMessage {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.red)
            }
        } footer: {
            Text("Makes iCloud match this device when your devices disagree. Your other devices then match it too.")
        }
        .confirmationDialog(
            "Replace iCloud Data?",
            isPresented: $isConfirming,
            titleVisibility: .visible
        ) {
            Button("Replace iCloud Data", role: .destructive, action: start)
        } message: {
            Text("iCloud will hold exactly this device's subscriptions, listening progress, and playlists. Anything in iCloud that isn't on this device is removed, and your other devices lose it too. Keep Unspliced open until the upload finishes.")
        }
    }

    @ViewBuilder
    private var status: some View {
        switch reupload.phase {
        case .idle:
            EmptyView()
        case .checking:
            ProgressView("Checking iCloud")
        case let .uploading(uploaded, total):
            ProgressView(value: Double(uploaded), total: Double(max(total, 1))) {
                Text("Uploading")
            } currentValueLabel: {
                Text("\(uploaded) of \(total) rows in iCloud")
            }
        case .removingLeftovers:
            ProgressView("Removing old iCloud records")
        case let .finished(removedCount):
            Label(
                "iCloud matches this device. Removed \(removedCount) old records.",
                systemImage: "checkmark.icloud"
            )
        }
    }

    private func start() {
        do {
            try appModel.reuploadICloudData(modelContext: modelContext)
            startErrorMessage = nil
        } catch {
            startErrorMessage = error.localizedDescription
        }
    }
}
