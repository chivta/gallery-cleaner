import SwiftUI
import GalleryCore

/// The swipe-session screen for one month.
/// A ZStack shows the current card on top and the next card peeking behind.
/// Drag gesture drives rotation + translation; past the threshold → fly off and record.
@MainActor
struct SwipeDeckView: View {
    /// Owned in @State so the session survives parent re-renders while pushed
    /// (State's initial value is only applied on first insertion).
    @State private var viewModel: SwipeSessionViewModel
    let photoSource: PhotoSourcing
    let reviewStore: ReviewStoring

    @State private var dragOffset: CGSize = .zero
    @State private var isFlying: Bool = false
    @State private var showTrash: Bool = false

    init(month: MonthPeriod, photoSource: PhotoSourcing, reviewStore: ReviewStoring) {
        _viewModel = State(initialValue: SwipeSessionViewModel(
            month: month,
            photoSource: photoSource,
            reviewStore: reviewStore
        ))
        self.photoSource = photoSource
        self.reviewStore = reviewStore
    }

    private static let dateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = L10n.locale.foundationLocale
        f.dateStyle = .medium
        f.timeStyle = .none
        return f
    }()

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.isFinished {
                completionView
            } else {
                // Day context label
                if let moment = viewModel.current {
                    Text(Self.dateFormatter.string(from: moment.startDate))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                }

                // Card stack
                ZStack {
                    // Next card (peeking behind)
                    if let next = viewModel.next {
                        cardView(for: next)
                            .scaleEffect(AppConstants.behindCardScale)
                            .offset(y: AppConstants.behindCardOffsetY)
                            .allowsHitTesting(false)
                    }

                    // Current (top) card. `.id` gives each moment a fresh view identity
                    // so per-card state (group scroll position, loaded images) resets.
                    if let current = viewModel.current {
                        cardView(for: current)
                            .id(current.id)
                            .offset(x: dragOffset.width, y: dragOffset.height)
                            .rotationEffect(.degrees(
                                Double(dragOffset.width) * AppConstants.rotationFactor
                            ))
                            // Labels appear on the side you're swiping towards:
                            // keep = right swipe → trailing, delete = left → leading.
                            .overlay(alignment: .trailing) {
                                keepLabel(offset: dragOffset.width)
                            }
                            .overlay(alignment: .leading) {
                                deleteLabel(offset: dragOffset.width)
                            }
                            .gesture(deckDragGesture(for: current))
                    }
                }
                .padding(.horizontal, AppConstants.horizontalPadding)
                .padding(.top, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

                // Action buttons
                actionButtons
                    .padding(.horizontal, AppConstants.horizontalPadding)
                    .padding(.top, AppConstants.verticalSpacing)

                // Progress bar
                ProgressBarView(viewModel: viewModel, showTrash: $showTrash)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(.spring(duration: AppConstants.springBackDuration)) {
                        viewModel.undo()
                    }
                } label: {
                    Label(L10n.t(.returnToPrevious), systemImage: "arrow.uturn.backward")
                }
                .disabled(!viewModel.canUndo)
            }
        }
        .sheet(isPresented: $showTrash) {
            TrashReviewView(photoSource: photoSource, reviewStore: reviewStore)
        }
        .onAppear {
            viewModel.startSessionCaching()
        }
        .onDisappear {
            viewModel.stopSessionCaching()
        }
    }

    // MARK: - Card builder

    @ViewBuilder
    private func cardView(for moment: MomentGroup) -> some View {
        if moment.isSingle {
            PhotoCardView(photoID: moment.photos[0].id, photoSource: photoSource)
        } else {
            GroupCardView(
                moment: moment,
                photoSource: photoSource,
                viewModel: viewModel,
                onSwipeCommit: { keepDirection in
                    commitSwipe(keepDirection: keepDirection, moment: moment)
                }
            )
        }
    }

    // MARK: - Drag gesture (single-photo card)

    /// Returns a drag gesture that only drives the deck for single-photo cards.
    /// Group cards manage their own horizontal-locked gesture internally.
    private func deckDragGesture(for moment: MomentGroup) -> some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard !isFlying, moment.isSingle else { return }
                dragOffset = value.translation
            }
            .onEnded { value in
                guard !isFlying, moment.isSingle else { return }
                let dx = value.translation.width
                if abs(dx) >= AppConstants.swipeCommitThreshold {
                    commitSwipe(keepDirection: dx > 0, moment: moment)
                } else {
                    withAnimation(.spring(duration: AppConstants.springBackDuration)) {
                        dragOffset = .zero
                    }
                }
            }
    }

    private func commitSwipe(keepDirection: Bool, moment: MomentGroup) {
        guard !isFlying else { return }
        isFlying = true
        let targetX: CGFloat = keepDirection
            ? AppConstants.flyOffOffscreenX
            : -AppConstants.flyOffOffscreenX

        withAnimation(.easeIn(duration: AppConstants.flyOffDuration)) {
            dragOffset = CGSize(width: targetX, height: dragOffset.height)
        } completion: {
            dragOffset = .zero
            isFlying = false
            viewModel.resolve(keepDirection: keepDirection)
        }
    }

    // MARK: - Overlay labels

    private func keepLabel(offset: CGFloat) -> some View {
        SwipeOverlayLabel(text: L10n.t(.keep), color: .green, offset: offset, positiveDirection: true)
    }

    private func deleteLabel(offset: CGFloat) -> some View {
        SwipeOverlayLabel(text: L10n.t(.delete), color: .red, offset: offset, positiveDirection: false)
    }

    // MARK: - Action buttons

    /// Delete on the left, keep on the right — mirroring the swipe directions.
    /// For group cards the labels reflect what the action will do: all photos
    /// when nothing is marked, the selection (rest gets the opposite) otherwise.
    private var actionButtons: some View {
        HStack(spacing: AppConstants.horizontalPadding) {
            Button {
                if let current = viewModel.current {
                    commitSwipe(keepDirection: false, moment: current)
                }
            } label: {
                Label(deleteButtonTitle, systemImage: "trash")
            }
            .buttonStyle(.bordered)
            .tint(.red)

            Spacer()

            Button {
                if let current = viewModel.current {
                    commitSwipe(keepDirection: true, moment: current)
                }
            } label: {
                Label(keepButtonTitle, systemImage: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .tint(.green)
        }
    }

    private var keepButtonTitle: String {
        guard let moment = viewModel.current, !moment.isSingle else { return L10n.t(.keep) }
        let marked = viewModel.keepMarks.count
        return marked == 0 ? L10n.t(.keepAll) : L10n.t(.keepSelectedFormat, marked)
    }

    private var deleteButtonTitle: String {
        guard let moment = viewModel.current, !moment.isSingle else { return L10n.t(.delete) }
        let marked = viewModel.keepMarks.count
        return marked == 0 ? L10n.t(.deleteAll) : L10n.t(.deleteSelectedFormat, marked)
    }

    // MARK: - Completion view

    @ViewBuilder
    private var completionView: some View {
        VStack(spacing: AppConstants.verticalSpacing * 2) {
            Spacer()

            ContentUnavailableView(
                L10n.t(.sessionDoneTitle),
                systemImage: "checkmark.seal.fill",
                description: Text(L10n.t(.sessionDoneBody))
            )

            if !viewModel.pendingDeleteIDs.isEmpty {
                Button {
                    showTrash = true
                } label: {
                    Label(
                        L10n.t(.deleteNowFormat, viewModel.pendingDeleteIDs.count),
                        systemImage: AppConstants.trashActionSymbol
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.red)
                .padding(.horizontal, AppConstants.horizontalPadding)
            }

            Spacer()
        }
        // Note: .sheet(isPresented: $showTrash) is attached at the top level of the view body,
        // so there is no duplicate sheet modifier here.
    }
}
