import OpenCastCore
import SwiftUI

struct PodcastHeroHeaderView: View {
    let subscription: SubscriptionRecord
    let podcast: PodcastCacheSnapshot?
    let artworkPreview: ArtworkPreview?
    let episodeCount: Int
    let unplayedCount: Int
    let lastRefreshedAt: Date?
    let isRefreshing: Bool
    let refreshErrorMessage: String?
    let health: FeedHealthStatus?
    let notificationHealth: NotificationFeedHealth?
    let primaryAction: PodcastPrimaryAction?
    let onPlay: (EpisodeListItemSnapshot) -> Void
    let onPreviewResolved: (ArtworkPreview) -> Void
    var onTitleMaxYChange: (CGFloat) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 16) {
            ArtworkPlaceholder(
                title: subscription.title,
                imageURL: podcast?.artworkURL ?? subscription.artworkURL,
                size: 300,
                preview: artworkPreview,
                shrinksToFit: true,
                onPreviewResolved: onPreviewResolved
            )
            .aspectRatio(1, contentMode: .fit)
            .containerRelativeFrame(.horizontal) { width, _ in
                min(max(width * 0.55, 120), 300)
            }
            .shadow(color: .black.opacity(0.16), radius: 18, y: 8)

            VStack(spacing: 5) {
                Text(subscription.title)
                    .font(.title2)
                    .bold()
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)

                if let author = subscription.author, !author.isEmpty {
                    Text(author)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .accessibilityElement(children: .combine)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.frame(in: .global).maxY
            } action: { maxY in
                onTitleMaxYChange(maxY)
            }

            PodcastHeaderMetadataView(
                episodeCount: episodeCount,
                unplayedCount: unplayedCount,
                lastRefreshedAt: lastRefreshedAt,
                isRefreshing: isRefreshing,
                refreshErrorMessage: refreshErrorMessage,
                health: health,
                notificationHealth: notificationHealth
            )

            PodcastDescriptionView(summary: podcast?.summary.map(HTMLPlainText.collapsedText(from:)) ?? "")

            if let primaryAction {
                PodcastPrimaryActionButton(action: primaryAction, onPlay: onPlay)
            }
        }
        .frame(maxWidth: .infinity)
    }
}
