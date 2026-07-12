import SwiftUI

/// Bottom bar: capsule progress track, reviewed label, kept/deleted counters, trash button.
struct ProgressBarView: View {
    @Bindable var viewModel: SwipeSessionViewModel
    @Binding var showTrash: Bool

    var body: some View {
        VStack(spacing: AppConstants.verticalSpacing) {
            // Progress track
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color(.systemGray5))
                        .frame(height: AppConstants.progressBarHeight)

                    Capsule()
                        .fill(Color.accentColor)
                        .frame(
                            width: geometry.size.width * viewModel.progress,
                            height: AppConstants.progressBarHeight
                        )
                        .animation(
                            .easeInOut(duration: AppConstants.progressAnimationDuration),
                            value: viewModel.progress
                        )
                }
            }
            .frame(height: AppConstants.progressBarHeight)

            // Counters row
            HStack {
                // Kept counter
                Label {
                    Text("\(viewModel.keptCount)")
                        .font(.subheadline.monospacedDigit())
                } icon: {
                    Image(systemName: AppConstants.keepSymbol)
                        .foregroundStyle(.green)
                }

                Spacer()

                // Reviewed label
                Text(L10n.t(.progressFormat, viewModel.reviewedCount, viewModel.totalCount))
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(.secondary)

                Spacer()

                // Deleted counter + trash sheet button
                HStack(spacing: 6) {
                    Label {
                        Text("\(viewModel.deletedCount)")
                            .font(.subheadline.monospacedDigit())
                    } icon: {
                        Image(systemName: AppConstants.deleteSymbol)
                            .foregroundStyle(.red)
                    }

                    if !viewModel.pendingDeleteIDs.isEmpty {
                        Button {
                            showTrash = true
                        } label: {
                            TrashBadgeIcon(count: viewModel.pendingDeleteIDs.count)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                    }
                }
            }
        }
        .padding(.horizontal, AppConstants.horizontalPadding)
        .padding(.vertical, AppConstants.progressBarVerticalPadding)
    }
}
