import SwiftUI
import GalleryCore

/// Card for a MomentGroup with more than one photo.
/// A vertical ScrollView inside the card lets the user compare near-duplicates.
/// Tapping a photo toggles its keep-mark.
/// The card also participates in the deck swipe gesture, but only after the gesture
/// is clearly horizontal — so vertical scroll inside still works.
@MainActor
struct GroupCardView: View {
    let moment: MomentGroup
    let photoSource: PhotoSourcing
    @Bindable var viewModel: SwipeSessionViewModel

    var onSwipeCommit: (Bool) -> Void  // true = keep (right), false = delete (left)

    // MARK: - Local drag state for gesture disambiguation

    @State private var localDragOffset: CGSize = .zero
    @State private var dragDirectionLocked: Bool? = nil  // true = horizontal, false = vertical

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: AppConstants.cardCornerRadius, style: .continuous)
                    .fill(Color(.systemBackground))
                    .shadow(
                        color: .black.opacity(AppConstants.cardShadowOpacity),
                        radius: AppConstants.cardShadowRadius,
                        x: 0,
                        y: AppConstants.cardShadowOffsetY
                    )

                VStack(spacing: 0) {
                    // Header
                    VStack(spacing: 4) {
                        Text(L10n.t(.groupCountFormat, moment.count))
                            .font(.headline)
                        Text(L10n.t(.groupHint))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.horizontal, AppConstants.horizontalPadding)
                    .padding(.top, AppConstants.monthCardPadding)
                    .padding(.bottom, 8)

                    // Scrollable photo list — each photo ~70 % of card height
                    ScrollView(.vertical, showsIndicators: false) {
                        LazyVStack(spacing: AppConstants.groupRowSpacing) {
                            ForEach(moment.photos) { photo in
                                photoRow(photo: photo, cardHeight: geometry.size.height)
                            }
                        }
                        .padding(.horizontal, AppConstants.horizontalPadding)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Footer buttons
                    footer
                        .padding(AppConstants.monthCardPadding)
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: AppConstants.cardCornerRadius, style: .continuous))
        // Keep / delete labels driven by the card's own horizontal drag only.
        // Parent-driven fly-off (action buttons) already applies its transforms
        // and overlays at the deck level, so no coupling here.
        .overlay(alignment: .leading) {
            SwipeOverlayLabel(
                text: L10n.t(.keep),
                color: .green,
                offset: localHorizontalDragOffset,
                positiveDirection: true
            )
        }
        .overlay(alignment: .trailing) {
            SwipeOverlayLabel(
                text: L10n.t(.delete),
                color: .red,
                offset: localHorizontalDragOffset,
                positiveDirection: false
            )
        }
        .rotationEffect(.degrees(localHorizontalDragOffset * AppConstants.rotationFactor))
        .offset(x: localHorizontalDragOffset)
        // simultaneousGesture so the card-level drag runs alongside the ScrollView's
        // internal gesture recognizer. Direction-locking inside the handler ensures
        // that vertical drags are ignored (yielding to the scroll) while horizontal
        // drags are captured and committed as deck swipes.
        .simultaneousGesture(localSwipeGesture)
    }

    // MARK: - Effective drag

    private var localHorizontalDragOffset: CGFloat {
        guard dragDirectionLocked == true else { return 0 }
        return localDragOffset.width
    }

    // MARK: - Local swipe gesture (horizontal-only)

    private var localSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                if dragDirectionLocked == nil {
                    let dx = abs(value.translation.width)
                    let dy = abs(value.translation.height)
                    if dx + dy > AppConstants.groupHorizontalDragThreshold {
                        let isHorizontal = dx > dy * AppConstants.groupHorizontalDragRatioThreshold
                        dragDirectionLocked = isHorizontal ? true : false
                    }
                }
                if dragDirectionLocked == true {
                    localDragOffset = value.translation
                }
            }
            .onEnded { value in
                defer {
                    localDragOffset = .zero
                    dragDirectionLocked = nil
                }
                guard dragDirectionLocked == true else { return }
                let dx = value.translation.width
                if abs(dx) >= AppConstants.swipeCommitThreshold {
                    onSwipeCommit(dx > 0)
                } else {
                    withAnimation(.spring(duration: AppConstants.springBackDuration)) {
                        localDragOffset = .zero
                    }
                }
            }
    }

    // MARK: - Sub-views

    @ViewBuilder
    private func photoRow(photo: PhotoRef, cardHeight: CGFloat) -> some View {
        let isMarked = viewModel.keepMarks.contains(photo.id)
        ZStack(alignment: .topTrailing) {
            PhotoCardView(photoID: photo.id, photoSource: photoSource)
                .frame(height: cardHeight * AppConstants.groupPhotoHeightFraction)
                .overlay(
                    RoundedRectangle(cornerRadius: AppConstants.cardCornerRadius, style: .continuous)
                        .strokeBorder(
                            isMarked ? Color.accentColor : Color.clear,
                            lineWidth: AppConstants.markBorderWidth
                        )
                )

            if isMarked {
                Image(systemName: "checkmark.circle.fill")
                    .font(.title2)
                    .foregroundStyle(.white, Color.accentColor)
                    .padding(AppConstants.markCheckPadding)
            }
        }
        .onTapGesture {
            viewModel.toggleKeepMark(id: photo.id)
        }
    }

    private var footer: some View {
        HStack(spacing: 10) {
            Button(L10n.t(.keepAll)) {
                viewModel.keepAll()
            }
            .buttonStyle(.bordered)
            .tint(.green)

            let marked = viewModel.keepMarks.count
            let total = moment.count
            Button(L10n.t(.keepMarkedFormat, marked, total - marked)) {
                viewModel.resolveGroup()
            }
            .buttonStyle(.borderedProminent)
            .disabled(marked == 0)
        }
        .frame(maxWidth: .infinity)
    }

}
