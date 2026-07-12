import Foundation

public enum CoreConstants {
    /// Photos whose consecutive creation-time gap is below this join the same moment group.
    public static let momentThreshold: TimeInterval = 180
}
