import SwiftUI

struct OpenCastTabRootView: View {
    @Environment(OpenCastAppModel.self) private var appModel

    @State private var isSearchPresented = false
    @State private var searchScope = SearchScope.library
    @State private var searchSheetDismissals = 0

    @Binding var selectedTab: AppSection
    @Binding var navigationPaths: AppNavigationPaths
    let nowPlayingNamespace: Namespace.ID
    let onAddByFeedURL: () -> Void
    let onImportOPMLFile: (URL) -> Void
    let onPresentNowPlaying: () -> Void

    // The fork has four tabs, which fit the iPhone Duo's bottom bar with
    // their titles, so it keeps titled tabs everywhere.
    var body: some View {
        TabView(selection: $selectedTab) {
            Tab(AppSection.library.title, systemImage: AppSection.library.systemImage, value: AppSection.library) {
                LibrarySplitView(
                    path: $navigationPaths[.library],
                    onOpenEpisode: openEpisode(on: .library),
                    onOpenPlaylist: openPlaylist(on: .library)
                ) {
                    LibraryView(
                        onSearchForPodcasts: searchForPodcasts,
                        onAddByFeedURL: onAddByFeedURL,
                        onImportOPMLFile: onImportOPMLFile,
                        onOpenPlaylist: { navigationPaths[.library] = [.playlistDetail(id: $0)] },
                        onOpenAdDetectionQueue: openAdDetection,
                        onOpenNotes: { navigationPaths[.library] = [.notes] }
                    )
                }
                .publishesActiveTabBarPlacement()
            }

            Tab(
                AppSection.downloads.title,
                systemImage: AppSection.downloads.systemImage,
                value: AppSection.downloads
            ) {
                NavigationStack(path: $navigationPaths[.downloads]) {
                    DownloadsView(
                        onOpenEpisode: openEpisode(on: .downloads),
                        onOpenStorage: {
                            navigationPaths[.downloads].append(.downloadStorage)
                        },
                        onOpenDownloadSettings: {
                            navigationPaths[.downloads].append(.downloadSettings)
                        }
                    )
                    .withOpenCastDestinations(
                        onOpenEpisode: openEpisode(on: .downloads)
                    )
                }
                .publishesActiveTabBarPlacement()
            }
            .badge(appModel.downloads.activeDownloadCount)

            Tab(AppSection.settings.title, systemImage: AppSection.settings.systemImage, value: AppSection.settings) {
                NavigationStack(path: $navigationPaths[.settings]) {
                    SettingsView()
                        .withOpenCastDestinations()
                }
                .publishesActiveTabBarPlacement()
            }

            Tab(
                AppSection.search.title,
                systemImage: AppSection.search.systemImage,
                value: AppSection.search,
                role: .search
            ) {
                NavigationStack(path: $navigationPaths[.search]) {
                    SearchView(
                        directoryService: appModel.podcastDirectoryService,
                        directoryResolver: appModel.podcastDirectoryResolver,
                        knownPodcasts: appModel.knownPodcasts,
                        scope: $searchScope,
                        isSearchPresented: $isSearchPresented,
                        onSheetDismissed: { searchSheetDismissals += 1 },
                        onOpenEpisode: openEpisode(on: .search),
                        onOpenPodcast: { feedURL in
                            navigationPaths[.search].append(.podcastDetail(feedURL: feedURL))
                        }
                    )
                    .withOpenCastDestinations(
                        onOpenEpisode: openEpisode(on: .search)
                    )
                }
                .publishesActiveTabBarPlacement()
            }
        }
        .environment(\.openDownloadSettings, OpenDownloadSettingsAction(perform: openDownloadSettings))
        .tabViewStyle(.sidebarAdaptable)
        .tabBarMinimizeBehavior(tabBarMinimizeBehavior)
        .tabViewBottomAccessory(isEnabled: showsTabAccessory) {
            tabAccessory
        }
        .sensoryFeedback(.success, trigger: appModel.library.subscriptionAddedToken)
        .sensoryFeedback(trigger: appModel.library.refreshCompletedToken) { _, _ in
            appModel.library.lastRefreshWasOffline ? .warning : .success
        }
        .onChange(of: selectedTab, initial: true) { _, selectedTab in
            isSearchPresented = selectedTab == .search
        }
        .focusedSceneValue(\.openCastCommandActions, commandActions)
    }

    private func openDownloadSettings() {
        selectedTab = .downloads
        navigationPaths[.downloads] = [.downloadSettings]
    }

    /// The Ad Detection queue lives in its section at the root of Downloads.
    private func openAdDetection() {
        selectedTab = .downloads
        navigationPaths[.downloads] = []
    }

    private func openEpisode(on section: AppSection) -> (String) -> Void {
        { episodeID in
            navigationPaths[section].append(.episodeDetail(id: episodeID))
        }
    }

    private func openPlaylist(on section: AppSection) -> (String) -> Void {
        { playlistID in
            navigationPaths[section].append(.playlistDetail(id: playlistID))
        }
    }

    private var showsTabAccessory: Bool {
        // Read so the Search sheet's dismissal re-evaluates the rule: a sample started
        // under that sheet sometimes leaves this view without the update that enables it.
        _ = searchSheetDismissals
        return appModel.playback.currentEpisode != nil
    }

    private var tabAccessory: some View {
        MiniPlayerView(
            onExpand: onPresentNowPlaying
        )
        .matchedTransitionSource(id: NowPlayingView.transitionSourceID, in: nowPlayingNamespace)
    }

    private func searchForPodcasts() {
        selectedTab = .search
        navigationPaths[.search] = []
        searchScope = .discover
        isSearchPresented = true
    }

    private var commandActions: OpenCastCommandActions {
        OpenCastCommandActions.make(
            playback: appModel.playback,
            focusSearch: {
                selectedTab = .search
                isSearchPresented = true
            }
        )
    }

    /// Off by default: every minimize or expand re-lays out the navigation stack
    /// inside the scroll callback, 40 to 55 ms stalls on an iPhone SE.
    private var tabBarMinimizeBehavior: TabBarMinimizeBehavior {
        appModel.appearanceSettings.minimizesTabBarOnScroll && selectedTab != .settings ? .onScrollDown : .never
    }
}
