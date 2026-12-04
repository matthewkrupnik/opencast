import SwiftData
import SwiftUI

/// One playlist: the episodes its rule matches, in rule order (show by show
/// when it lists its shows), or in the order its rows were dragged to.
/// Tapping a row plays from there. The rule decides membership, so rows
/// cannot be removed; Edit drags them, saving the listed order. Changing a
/// rule in Playlist Settings re-evaluates the list in place.
///
/// The body reads the evaluation once, through the app model's memo, which
/// recomputes only when a token the rule depends on changes. The body never
/// reads the playing playlist's remainder.
struct SmartPlaylistDetailView: View {
    @Environment(OpenCastAppModel.self) private var appModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var modelContext
    @State private var visibleEpisodeCount = EpisodeCatalogContinuation.pageSize
    @State private var isShowingSettings = false
    @State private var editMode: EditMode = .inactive

    let summary: PlaylistSummary
    var onOpenEpisode: (String) -> Void = { _ in }

    var body: some View {
        let evaluation = appModel.smartPlaylistEvaluation(for: summary)
        let visibleEpisodes = evaluation.episodes.prefix(visibleEpisodeCount)
        let canReorder = appModel.canReorderPlaylist(summary)

        List {
            if summary.hasUnreadableRule {
                ContentUnavailableView(
                    "Rules Unavailable",
                    systemImage: "music.note.list",
                    description: Text("These rules need a newer version of the app.")
                )
            } else if evaluation.episodes.isEmpty {
                ContentUnavailableView(
                    "No Matching Episodes",
                    systemImage: "music.note.list",
                    description: Text("No episodes match these rules. Change a rule in Playlist Settings to include more.")
                )
            } else {
                ForEach(visibleEpisodes) { episode in
                    PlaylistEpisodeRowView(
                        playlistID: summary.playlistID,
                        episode: episode,
                        onOpenEpisode: onOpenEpisode
                    )
                    .modifier(PodcastEpisodeSwipeActionsModifier(episode: episode))
                    .moveDisabled(!canReorder)
                }
                .onMove(perform: moveEpisodes)
                EpisodeCatalogContinuation(totalCount: evaluation.count, visibleCount: $visibleEpisodeCount)
            }
        }
        .animation(listAnimation, value: visibleEpisodes.map(\.episodeID))
        .navigationTitle(summary.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if canReorder || editMode.isEditing {
                ToolbarItem(placement: .topBarTrailing) {
                    EditButton()
                }
            }
            ToolbarItem(placement: .primaryAction) {
                PlaylistActionsMenu(
                    summary: summary,
                    canDownloadAll: appModel.hasPlaylistDownloadAllCandidates(summary.playlistID),
                    onShowSettings: showSettings
                )
            }
        }
        // On the screen, not the toolbar menu: toolbar items rebuild on every
        // rule change, which tore down the Shows picker mid-pick.
        .sheet(isPresented: $isShowingSettings) {
            settingsSheet
        }
        // The age clause measures from the library's reference date; a
        // playlist opened from the playing-from pill never passes through
        // the Library screen that advances it.
        // Also when returning from an episode, which may have finished it.
        .onAppear {
            appModel.library.advanceNewEpisodeReferenceDate()
            appModel.pruneManualOrder(of: summary.playlistID, modelContext: modelContext)
        }
        .environment(\.editMode, $editMode)
    }

    private var settingsSheet: some View {
        NavigationStack {
            PlaylistSettingsForm(tint: summary.tint, rule: summary.rule, onTintChange: setTint, onChange: setRule)
                .navigationTitle("Playlist Settings")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { isShowingSettings = false }
                    }
                }
        }
    }

    private var listAnimation: Animation? {
        reduceMotion ? nil : .default
    }

    private func showSettings() {
        isShowingSettings = true
    }

    private func setTint(_ tint: PlaylistTint) {
        appModel.performPlaylistMutation {
            appModel.playlists.setTint(tint, for: summary.playlistID, modelContext: modelContext)
        }
    }

    private func moveEpisodes(fromOffsets source: IndexSet, toOffset destination: Int) {
        appModel.movePlaylistEpisodes(
            in: summary,
            fromOffsets: source,
            toOffset: destination,
            modelContext: modelContext
        )
    }

    private func setRule(_ rule: PlaylistRule) {
        appModel.performPlaylistMutation {
            appModel.playlists.setRule(rule, for: summary.playlistID, modelContext: modelContext)
        }
    }
}
