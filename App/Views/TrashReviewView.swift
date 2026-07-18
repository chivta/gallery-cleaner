import SwiftUI

/// Sheet: shows photos queued for deletion, allows restoring individual items,
/// displays estimated space, and executes the batch delete.
@MainActor
struct TrashReviewView: View {
    let photoSource: PhotoSourcing
    let reviewStore: ReviewStoring

    @Environment(\.dismiss) private var dismiss

    @State private var selectedForRestore: Set<String> = []
    @State private var errorMessage: String? = nil
    @State private var showError: Bool = false
    @State private var showSuccess: Bool = false
    @State private var isDeleting: Bool = false
    /// Recomputed once per queue change — asset-resource enumeration is too slow for every render.
    @State private var estimatedSpaceText: String = ""

    private var pendingIDs: [String] { reviewStore.pendingDeleteIDs }

    private static let columns = Array(
        repeating: GridItem(.flexible(), spacing: AppConstants.trashGridSpacing),
        count: AppConstants.trashGridColumns
    )

    var body: some View {
        NavigationStack {
            Group {
                if pendingIDs.isEmpty {
                    ContentUnavailableView(
                        L10n.t(.trashEmpty),
                        systemImage: "trash"
                    )
                } else {
                    VStack(spacing: 0) {
                        ScrollView {
                            LazyVGrid(columns: Self.columns, spacing: AppConstants.trashGridSpacing) {
                                ForEach(pendingIDs, id: \.self) { id in
                                    ThumbnailCell(
                                        photoID: id,
                                        photoSource: photoSource,
                                        isSelected: selectedForRestore.contains(id)
                                    ) {
                                        toggleSelection(id: id)
                                    }
                                }
                            }
                        }

                        footer
                    }
                }
            }
            .navigationTitle(L10n.t(.trashTitle))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(L10n.t(.done)) { dismiss() }
                }
            }
            .alert(L10n.t(.trashTitle), isPresented: $showError) {
                Button(L10n.t(.done), role: .cancel) { }
            } message: {
                Text(errorMessage ?? "")
            }
            .task(id: pendingIDs) {
                estimatedSpaceText = formattedBytes(photoSource.estimatedBytes(ids: pendingIDs))
            }
            .overlay(alignment: .top) {
                if showSuccess {
                    Text(L10n.t(.deleteSuccess))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Color.green)
                        .clipShape(Capsule())
                        .padding(.top, 8)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 10) {
            if !selectedForRestore.isEmpty {
                Button {
                    restoreSelected()
                } label: {
                    Label(L10n.t(.restore), systemImage: "arrow.uturn.backward")
                }
                .buttonStyle(.bordered)
            }

            Text(L10n.t(.estimatedSpaceFormat, estimatedSpaceText))
                .font(.footnote)
                .foregroundStyle(.secondary)

            Button(role: .destructive) {
                Task { await performDelete() }
            } label: {
                if isDeleting {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text(L10n.t(.deleteNowFormat, pendingIDs.count))
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
            .disabled(isDeleting || pendingIDs.isEmpty)
        }
        .padding(AppConstants.horizontalPadding)
        .background(Color(.systemGroupedBackground))
    }

    // MARK: - Actions

    private func toggleSelection(id: String) {
        if selectedForRestore.contains(id) {
            selectedForRestore.remove(id)
        } else {
            selectedForRestore.insert(id)
        }
    }

    private func restoreSelected() {
        for id in selectedForRestore {
            reviewStore.unrecord(.delete, id: id)
        }
        selectedForRestore = []
    }

    private func performDelete() async {
        let ids = pendingIDs
        isDeleting = true
        defer { isDeleting = false }

        do {
            try await photoSource.performDelete(ids: ids)
            reviewStore.finalizeDeleted(ids: ids)
            Log.info("trash delete performed", ["count": ids.count])
            withAnimation {
                showSuccess = true
            }
            try? await Task.sleep(for: .seconds(2))
            withAnimation {
                showSuccess = false
            }
            dismiss()
        } catch let appError as AppError {
            if appError == .deleteCancelled {
                // User cancelled the system dialog — dismiss alert silently
                return
            }
            Log.error("trash delete failed", error: appError)
            errorMessage = L10n.t(L10n.key(forErrorCode: appError.code))
            showError = true
        } catch {
            Log.error("trash delete unknown error", error: error)
            errorMessage = L10n.t(.errorUnknown)
            showError = true
        }
    }

    // MARK: - Helpers

    private func formattedBytes(_ bytes: Int64) -> String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: bytes)
    }
}

// MARK: - Thumbnail cell

private struct ThumbnailCell: View {
    let photoID: String
    let photoSource: PhotoSourcing
    let isSelected: Bool
    let onTap: () -> Void

    @State private var image: UIImage? = nil

    var body: some View {
        ZStack(alignment: .topTrailing) {
            GeometryReader { geometry in
                Group {
                    if let image {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: geometry.size.width, height: geometry.size.height)
                            .clipped()
                    } else {
                        Color(.systemGray5)
                            .overlay(ProgressView())
                    }
                }
                .frame(width: geometry.size.width, height: geometry.size.height)
                .clipShape(RoundedRectangle(cornerRadius: AppConstants.trashThumbnailCornerRadius))
            }
            .aspectRatio(1, contentMode: .fit)

            if isSelected {
                Image(systemName: "arrow.uturn.backward.circle.fill")
                    .font(.title3)
                    .foregroundStyle(.white, Color.accentColor)
                    .padding(4)
            }
        }
        .onTapGesture { onTap() }
        .task(id: photoID) {
            image = await photoSource.loadImage(id: photoID, targetSize: AppConstants.trashThumbnailSize)
        }
    }
}
