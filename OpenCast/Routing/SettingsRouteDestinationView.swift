import SwiftUI

struct SettingsRouteDestinationView: View {
    let route: SettingsRoute

    var body: some View {
        switch route {
        case .playback:
            SettingsPlaybackView()
        case .sleepTimer:
            SettingsSleepTimerView()
        case .lookAndFeel:
            SettingsLookAndFeelView()
        case .appIcon:
            SettingsAppIconView()
        case .notifications:
            SettingsNotificationsView()
        case .transcription:
            SettingsTranscriptionView()
        case .adSkipping:
            SettingsAdSkippingView()
        case .skipSound:
            SettingsSkipSoundView()
        case .aiServices:
            SettingsAIServicesView()
        case .sync:
            SettingsSyncView()
        case .storage:
            SettingsStorageView()
        case .importExport:
            SettingsImportExportView()
        case .listeningHistory:
            ListeningHistoryView()
        case .help:
            HelpHubView()
        case .helpTopic(let id):
            HelpTopicView(topicID: id)
        case .about:
            SettingsAboutView()
        case .acknowledgements:
            SettingsAcknowledgementsView()
        case .acknowledgement(let id):
            SettingsAcknowledgementView(id: id)
        case .diagnostics:
            DiagnosticsView()
        case .refreshLogs:
            RefreshLogListView()
        case .deleteData:
            SettingsDeleteDataView()
        }
    }
}
