import SwiftUI

enum AppIconOption: String, CaseIterable, Identifiable, Sendable {
    case ember = "AppIcon"
    case cream = "AppIconCream"
    case teal = "AppIconTeal"
    case cobalt = "AppIconCobalt"
    case sage = "AppIconSage"
    case violet = "AppIconViolet"
    case obsidian = "AppIconObsidian"

    static let primary: AppIconOption = .ember

    init(alternateIconName: String?) {
        self = alternateIconName.flatMap(AppIconOption.init(rawValue:)) ?? .primary
    }

    var id: String {
        rawValue
    }

    /// `nil` is how `UIApplication.setAlternateIconName` selects the primary.
    var alternateIconName: String? {
        self == .primary ? nil : rawValue
    }

    var title: String {
        switch self {
        case .ember:
            "Ember"
        case .cream:
            "Cream"
        case .teal:
            "Teal"
        case .cobalt:
            "Cobalt"
        case .sage:
            "Sage"
        case .violet:
            "Violet"
        case .obsidian:
            "Obsidian"
        }
    }

    var previewImage: ImageResource {
        switch self {
        case .ember:
            .appIconPreviewEmber
        case .cream:
            .appIconPreviewCream
        case .teal:
            .appIconPreviewTeal
        case .cobalt:
            .appIconPreviewCobalt
        case .sage:
            .appIconPreviewSage
        case .violet:
            .appIconPreviewViolet
        case .obsidian:
            .appIconPreviewObsidian
        }
    }
}
