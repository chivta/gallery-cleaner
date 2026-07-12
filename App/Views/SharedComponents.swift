import SwiftUI

/// KEEP / DELETE label that fades in with horizontal drag distance.
/// Shared by the single-photo deck card and the group card.
struct SwipeOverlayLabel: View {
    let text: String
    let color: Color
    /// Current horizontal drag offset of the card.
    let offset: CGFloat
    /// true → label reacts to rightward drag (keep); false → leftward (delete).
    let positiveDirection: Bool

    var body: some View {
        let magnitude = positiveDirection ? max(offset, 0) : max(-offset, 0)
        let opacity = min(magnitude / AppConstants.overlayFullOpacityThreshold, 1)
        Text(text)
            .font(.system(size: AppConstants.overlayLabelFontSize, weight: .heavy))
            .foregroundStyle(color)
            .padding(AppConstants.overlayLabelPadding)
            .background(color.opacity(AppConstants.overlayLabelBackgroundOpacity))
            .clipShape(RoundedRectangle(cornerRadius: AppConstants.overlayLabelCornerRadius))
            .padding(AppConstants.horizontalPadding)
            .opacity(opacity)
    }
}

/// Trash icon with a red count badge. Shared by the home toolbar and the progress bar.
struct TrashBadgeIcon: View {
    let count: Int

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Image(systemName: AppConstants.trashActionSymbol)

            if count > 0 {
                Text("\(count)")
                    .font(.system(size: AppConstants.badgeFontSize, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(AppConstants.badgePadding)
                    .background(Color.red)
                    .clipShape(Circle())
                    .offset(x: AppConstants.badgeOffset, y: -AppConstants.badgeOffset)
            }
        }
    }
}
