// `FileManager.containerURL(forSecurityApplicationGroupIdentifier:)` where corelibs Foundation
// leaves it out (Linux, Android): an app group's shared container is a folder named after the
// group under the user's Application Support directory, made on first use.
#if os(Linux) || os(Android)
import Foundation

extension FileManager {
    public func containerURL(forSecurityApplicationGroupIdentifier groupIdentifier: String) -> URL? {
        guard !groupIdentifier.isEmpty, !groupIdentifier.contains("/"),
              let support = urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let url = support.appendingPathComponent("Group Containers", isDirectory: true)
            .appendingPathComponent(groupIdentifier, isDirectory: true)
        do { try createDirectory(at: url, withIntermediateDirectories: true) } catch { return nil }
        return url
    }
}
#endif
