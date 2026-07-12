import Photos
import UIKit
import GalleryCore

// MARK: - Constants

private enum Constants {
    static let primaryResourceType: PHAssetResourceType = .photo
    static let fileSizeKey = "fileSize"
}

// MARK: - PhotoLibraryService

final class PhotoLibraryService: PhotoSourcing {

    // MARK: - Private state

    private let cachingManager = PHCachingImageManager()

    // MARK: - PhotoSourcing

    func requestAccess() async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
        switch status {
        case .authorized:
            Log.info("photo library access granted", ["status": "authorized"])
            return true
        case .limited:
            Log.info("photo library access granted", ["status": "limited"])
            return true
        case .denied:
            Log.info("photo library access denied", ["status": "denied"])
            return false
        case .restricted:
            Log.info("photo library access denied", ["status": "restricted"])
            return false
        case .notDetermined:
            Log.info("photo library access not determined", ["status": "notDetermined"])
            return false
        @unknown default:
            Log.info("photo library access unknown status", ["status": "unknown"])
            return false
        }
    }

    func fetchAllPhotos() async -> [PhotoRef] {
        await Task.detached(priority: .userInitiated) {
            let options = PHFetchOptions()
            options.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            let sortDescriptor = NSSortDescriptor(key: "creationDate", ascending: true)
            options.sortDescriptors = [sortDescriptor]
            options.fetchLimit = 0

            let result = PHAsset.fetchAssets(with: options)
            var refs: [PhotoRef] = []
            refs.reserveCapacity(result.count)

            result.enumerateObjects { asset, _, _ in
                guard let creationDate = asset.creationDate else { return }
                let ref = PhotoRef(
                    id: asset.localIdentifier,
                    creationDate: creationDate,
                    pixelWidth: asset.pixelWidth,
                    pixelHeight: asset.pixelHeight
                )
                refs.append(ref)
            }

            Log.info("photo fetch complete", ["count": refs.count])
            return refs
        }.value
    }

    func loadImage(id: String, targetSize: CGSize) async -> UIImage? {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: [id], options: nil)
        guard let asset = fetchResult.firstObject else {
            Log.debug("loadImage: asset not found", ["id": id])
            return nil
        }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .fast
        options.isSynchronous = false

        return await withCheckedContinuation { continuation in
            var resumed = false
            cachingManager.requestImage(
                for: asset,
                targetSize: targetSize,
                contentMode: .aspectFit,
                options: options
            ) { image, info in
                // Skip degraded (low-quality placeholder) callbacks; wait for the final result.
                let isDegraded = (info?[PHImageResultIsDegradedKey] as? Bool) ?? false
                if isDegraded { return }

                guard !resumed else { return }
                resumed = true
                continuation.resume(returning: image)
            }
        }
    }

    func startCaching(ids: [String], targetSize: CGSize) {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var assets: [PHAsset] = []
        fetchResult.enumerateObjects { asset, _, _ in assets.append(asset) }

        let options = PHImageRequestOptions()
        options.deliveryMode = .highQualityFormat
        options.isNetworkAccessAllowed = true
        options.resizeMode = .fast

        cachingManager.startCachingImages(
            for: assets,
            targetSize: targetSize,
            contentMode: .aspectFit,
            options: options
        )
    }

    func stopCaching() {
        cachingManager.stopCachingImagesForAllAssets()
    }

    func performDelete(ids: [String]) async throws {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)

        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetChangeRequest.deleteAssets(fetchResult)
            }
            Log.info("performDelete succeeded", ["count": ids.count])
        } catch let phError as PHPhotosError where phError.code == .userCancelled {
            Log.info("performDelete cancelled by user", ["count": ids.count])
            throw AppError.deleteCancelled
        } catch {
            Log.error("performDelete failed", error: error, ["count": ids.count])
            throw AppError.deleteFailed
        }
    }

    func estimatedBytes(ids: [String]) -> Int64 {
        let fetchResult = PHAsset.fetchAssets(withLocalIdentifiers: ids, options: nil)
        var total: Int64 = 0

        fetchResult.enumerateObjects { asset, _, _ in
            let resources = PHAssetResource.assetResources(for: asset)
            // Use the primary photo resource; fall back to the first resource when absent.
            let primary = resources.first(where: { $0.type == Constants.primaryResourceType })
                ?? resources.first

            guard let resource = primary else { return }

            // fileSize is available via KVC on PHAssetResource but is not part of its
            // public Swift interface; we guard the optional safely and fall back to 0.
            let bytes = resource.value(forKey: Constants.fileSizeKey) as? Int64 ?? 0
            total += bytes
        }

        return total
    }
}
