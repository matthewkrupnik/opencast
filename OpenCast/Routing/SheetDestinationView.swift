import SwiftUI

struct SheetDestinationView: View {
    @Environment(OpenCastAppModel.self) private var appModel

    let destination: SheetDestination
    let onDismiss: () -> Void

    var body: some View {
        content
    }

    @ViewBuilder
    private var content: some View {
        switch destination {
        case .addByFeedURL(let onGoToShow):
            AddByFeedURLSheet(
                directoryService: appModel.podcastDirectoryService,
                resolver: appModel.podcastDirectoryResolver,
                knownPodcasts: appModel.knownPodcasts,
                onClose: onDismiss,
                onGoToShow: onGoToShow
            )
        case .analysisKeyRequired(let request):
            AnalysisKeyRequiredView(request: request)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .episodeDiagnostics(let episodeID):
            EpisodeDiagnosticsSheet(episodeID: episodeID)
        case .helpTopic(let id):
            HelpTopicSheet(topicID: id)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .importOPMLFile(let url):
            OPMLFileImportView(url: url)
        case .nukeConfirmation:
            NukeConfirmationSheet()
        case .onboarding:
            OnboardingView(
                directoryService: appModel.podcastDirectoryService,
                directoryResolver: appModel.podcastDirectoryResolver,
                knownPodcasts: appModel.knownPodcasts,
                onCompleted: onDismiss
            )
        case .podcastPreview(let request, let presenter):
            PodcastPreviewSheet(
                request: request,
                directoryService: appModel.podcastDirectoryService,
                resolver: appModel.podcastDirectoryResolver,
                knownPodcasts: appModel.knownPodcasts,
                presenter: presenter,
                onClose: onDismiss
            )
        case .podcastPlaybackSettings(let feedURL):
            PodcastPlaybackSettingsView(feedURL: feedURL)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .podcastDownloadSettings(let feedURL):
            PodcastDownloadSettingsSheet(feedURL: feedURL)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .transcriptRecap(let episodeID, let kind, let playhead):
            TranscriptRecapSheet(episodeID: episodeID, kind: kind, playhead: playhead)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        case .transcriptAsk(let episodeID):
            TranscriptAskSheet(episodeID: episodeID)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }
}
