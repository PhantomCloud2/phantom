import Foundation

public enum FilePath {
    public static let packageName: String = Bundle.main.infoDictionary?["BASE_BUNDLE_IDENTIFIER"] as? String ?? "unknown"
    public static let groupName: String = "group.\(packageName)"
    
    public static let sharedDirectory: URL = {
        guard let url = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupName) else {
            fatalError("Failed to get shared directory URL")
        }
        return url
    }()
    
    public static let cacheDirectory: URL = {
        sharedDirectory
            .appendingPathComponent("Library", isDirectory: true)
            .appendingPathComponent("Caches", isDirectory: true)
    }()
    
    public static let workingDirectory: URL = {
        cacheDirectory.appendingPathComponent("Working", isDirectory: true)
    }()
}

public extension URL {
    var fileName: String {
        relativePath.components(separatedBy: "/").last ?? ""
    }
}
