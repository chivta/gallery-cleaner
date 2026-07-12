import CoreGraphics

/// All UI magic numbers in one place. Nothing hard-coded in views.
enum AppConstants {

    // MARK: - Swipe gesture

    /// Horizontal translation past which a swipe commits (keep or delete).
    static let swipeCommitThreshold: CGFloat = 100

    /// Degrees of rotation applied per point of horizontal drag.
    /// E.g. dragging 100 pt produces 100 * rotationFactor degrees.
    static let rotationFactor: Double = 0.035

    /// Duration of the fly-off animation when a swipe commits.
    static let flyOffDuration: Double = 0.35

    /// Duration of the spring-back animation when a swipe is cancelled.
    static let springBackDuration: Double = 0.4

    /// Horizontal distance the card travels off-screen during fly-off.
    static let flyOffOffscreenX: CGFloat = 600

    // MARK: - Card appearance

    /// Corner radius for photo / group cards.
    static let cardCornerRadius: CGFloat = 20

    /// Scale factor applied to the card behind the current top card.
    static let behindCardScale: CGFloat = 0.95

    /// Vertical offset (downward) applied to the card behind the top card.
    static let behindCardOffsetY: CGFloat = 12

    // MARK: - Overlay labels

    /// Drag distance at which a keep/delete overlay label reaches full opacity.
    static let overlayFullOpacityThreshold: CGFloat = 80

    // MARK: - Deck prefetch

    /// Number of upcoming moments whose first photos are pre-warmed in the image cache.
    static let deckPrefetchDepth: Int = 6

    // MARK: - Thumbnail sizes

    /// Small thumbnail used in the HomeView month card collage.
    static let homeThumbnailSize: CGSize = CGSize(width: 72, height: 72)

    /// Thumbnail used in the TrashReviewView grid.
    static let trashThumbnailSize: CGSize = CGSize(width: 120, height: 120)

    /// Full-resolution target size used for the main swipe card.
    static let cardImageSize: CGSize = CGSize(width: 800, height: 1000)

    /// Image size used in the GroupCardView photo list rows.
    static let groupRowImageSize: CGSize = CGSize(width: 600, height: 800)

    // MARK: - Grid columns

    /// Number of columns in the TrashReviewView photo grid.
    static let trashGridColumns: Int = 3

    // MARK: - Paddings & spacing

    /// Standard horizontal padding used across screens.
    static let horizontalPadding: CGFloat = 16

    /// Standard vertical spacing between major sections.
    static let verticalSpacing: CGFloat = 12

    /// Padding inside month cards on the home screen.
    static let monthCardPadding: CGFloat = 14

    /// Corner radius for month cards on the home screen.
    static let monthCardCornerRadius: CGFloat = 14

    /// Gap between thumbnails in the HomeView collage strip.
    static let homeThumbnailSpacing: CGFloat = 4

    /// Corner radius applied to HomeView thumbnails.
    static let homeThumbnailCornerRadius: CGFloat = 6

    /// Corner radius applied to TrashReviewView thumbnails.
    static let trashThumbnailCornerRadius: CGFloat = 8

    /// Height of the progress bar capsule track.
    static let progressBarHeight: CGFloat = 6

    /// Vertical padding above and below the progress bar section.
    static let progressBarVerticalPadding: CGFloat = 10

    // MARK: - Group card

    /// Fraction of card height each photo row occupies in GroupCardView,
    /// so the next photo peeks from below.
    static let groupPhotoHeightFraction: CGFloat = 0.70

    /// Minimum horizontal movement before a drag in GroupCardView is treated
    /// as a deck swipe rather than a vertical scroll inside the card.
    static let groupHorizontalDragThreshold: CGFloat = 12

    /// Minimum ratio of |dx|/|dy| required to lock a drag as horizontal.
    static let groupHorizontalDragRatioThreshold: CGFloat = 1.5

    // MARK: - Swipe overlay labels

    /// Font size of the KEEP / DELETE overlay labels on cards.
    static let overlayLabelFontSize: CGFloat = 28

    /// Padding inside the overlay label chip.
    static let overlayLabelPadding: CGFloat = 8

    /// Corner radius of the overlay label chip.
    static let overlayLabelCornerRadius: CGFloat = 8

    /// Background opacity of the overlay label chip.
    static let overlayLabelBackgroundOpacity: Double = 0.15

    // MARK: - Count badge (trash buttons)

    /// Font size of the red count badge.
    static let badgeFontSize: CGFloat = 10

    /// Padding inside the badge circle.
    static let badgePadding: CGFloat = 2

    /// Top-trailing offset of the badge relative to its icon.
    static let badgeOffset: CGFloat = 8

    // MARK: - Card shadow

    static let cardShadowOpacity: Double = 0.15
    static let cardShadowRadius: CGFloat = 8
    static let cardShadowOffsetY: CGFloat = 4

    // MARK: - Group card marks

    /// Border width of a keep-marked photo in the group card.
    static let markBorderWidth: CGFloat = 3

    /// Padding of the checkmark icon on a marked photo.
    static let markCheckPadding: CGFloat = 10

    /// Vertical spacing between photo rows inside the group card.
    static let groupRowSpacing: CGFloat = 8

    // MARK: - Misc animation & grid

    /// Duration of the progress bar fill animation.
    static let progressAnimationDuration: Double = 0.2

    /// Spacing between cells in the trash review grid.
    static let trashGridSpacing: CGFloat = 2

    // MARK: - Session progress bar action buttons

    /// SF Symbol name for the "kept" counter.
    static let keepSymbol: String = "hand.thumbsup.fill"

    /// SF Symbol name for the "deleted" counter.
    static let deleteSymbol: String = "trash.fill"

    /// SF Symbol name for the trash action button.
    static let trashActionSymbol: String = "trash"
}
