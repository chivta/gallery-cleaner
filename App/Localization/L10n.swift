import Foundation

enum AppLocale: String, CaseIterable {
    case en
    case uk

    static var detected: AppLocale {
        Locale.preferredLanguages.first?.lowercased().hasPrefix("uk") == true ? .uk : .en
    }

    /// For date formatting consistent with the UI language.
    var foundationLocale: Locale {
        switch self {
        case .en: return Locale(identifier: "en_US")
        case .uk: return Locale(identifier: "uk_UA")
        }
    }
}

/// The single translation map. Every user-facing string in the app goes through here;
/// views contain no hard-coded text.
enum L10n {
    static var locale: AppLocale = .detected

    enum Key: String, CaseIterable {
        // Home
        case homeTitle
        case homeSubtitle
        case loadingLibrary
        case emptyLibrary
        case photosCountFormat        // %d
        case reviewedPercentFormat    // %d
        case permissionTitle
        case permissionBody
        case openSettings
        // Swipe session
        case keep
        case delete
        case returnToPrevious
        case groupCountFormat         // %d
        case groupHint
        case keepAll
        case deleteAll
        case keepSelectedFormat       // %d
        case deleteSelectedFormat     // %d
        case progressFormat           // %d of %d
        case sessionDoneTitle
        case sessionDoneBody
        // Trash
        case trashTitle
        case trashEmpty
        case restore
        case deleteNowFormat          // %d
        case estimatedSpaceFormat     // %@ formatted byte count
        case deleteSuccess
        // General
        case done
        case cancel
        // Errors
        case errorPhotoAccessDenied
        case errorDeleteCancelled
        case errorDeleteFailed
        case errorUnknown
    }

    static func t(_ key: Key) -> String {
        table[key]?[locale] ?? key.rawValue
    }

    static func t(_ key: Key, _ args: CVarArg...) -> String {
        String(format: t(key), arguments: args)
    }

    /// The one place backend-style error codes map to translation keys.
    static func key(forErrorCode code: String) -> Key {
        switch code {
        case "photo_access_denied": return .errorPhotoAccessDenied
        case "delete_cancelled": return .errorDeleteCancelled
        case "delete_failed": return .errorDeleteFailed
        default: return .errorUnknown
        }
    }

    private static let table: [Key: [AppLocale: String]] = [
        .homeTitle: [.en: "Gallery Cleaner", .uk: "Чистка галереї"],
        .homeSubtitle: [.en: "Months with the most photos come first", .uk: "Спершу місяці з найбільшою кількістю фото"],
        .loadingLibrary: [.en: "Loading your library…", .uk: "Завантаження бібліотеки…"],
        .emptyLibrary: [.en: "No photos found", .uk: "Фотографій не знайдено"],
        .photosCountFormat: [.en: "%d photos", .uk: "%d фото"],
        .reviewedPercentFormat: [.en: "%d%% reviewed", .uk: "%d%% переглянуто"],
        .permissionTitle: [.en: "Photo access needed", .uk: "Потрібен доступ до фото"],
        .permissionBody: [.en: "Allow full photo access in Settings to clean your gallery.", .uk: "Надайте повний доступ до фото в Налаштуваннях, щоб очистити галерею."],
        .openSettings: [.en: "Open Settings", .uk: "Відкрити Налаштування"],

        .keep: [.en: "Keep", .uk: "Залишити"],
        .delete: [.en: "Delete", .uk: "Видалити"],
        .returnToPrevious: [.en: "Return", .uk: "Повернутися"],
        .groupCountFormat: [.en: "%d similar photos", .uk: "%d схожих фото"],
        .groupHint: [.en: "Scroll and tap the best ones to keep", .uk: "Прокрутіть і торкніться найкращих, щоб залишити"],
        .keepAll: [.en: "Keep all", .uk: "Залишити всі"],
        .deleteAll: [.en: "Delete all", .uk: "Видалити всі"],
        .keepSelectedFormat: [.en: "Keep selected (%d)", .uk: "Залишити вибрані (%d)"],
        .deleteSelectedFormat: [.en: "Delete selected (%d)", .uk: "Видалити вибрані (%d)"],
        .progressFormat: [.en: "%d of %d", .uk: "%d з %d"],
        .sessionDoneTitle: [.en: "Month reviewed!", .uk: "Місяць переглянуто!"],
        .sessionDoneBody: [.en: "Review your delete queue or pick another month.", .uk: "Перегляньте чергу видалення або оберіть інший місяць."],

        .trashTitle: [.en: "To delete", .uk: "До видалення"],
        .trashEmpty: [.en: "Nothing queued for deletion", .uk: "Нічого не додано до видалення"],
        .restore: [.en: "Restore", .uk: "Відновити"],
        .deleteNowFormat: [.en: "Delete %d photos", .uk: "Видалити %d фото"],
        .estimatedSpaceFormat: [.en: "≈ %@ will be freed", .uk: "≈ %@ буде звільнено"],
        .deleteSuccess: [.en: "Deleted. Photos moved to Recently Deleted.", .uk: "Видалено. Фото переміщено в «Нещодавно видалені»."],

        .done: [.en: "Done", .uk: "Готово"],
        .cancel: [.en: "Cancel", .uk: "Скасувати"],

        .errorPhotoAccessDenied: [.en: "Photo access was denied", .uk: "Доступ до фото відхилено"],
        .errorDeleteCancelled: [.en: "Deletion was cancelled", .uk: "Видалення скасовано"],
        .errorDeleteFailed: [.en: "Couldn't delete photos", .uk: "Не вдалося видалити фото"],
        .errorUnknown: [.en: "Something went wrong", .uk: "Щось пішло не так"],
    ]
}
