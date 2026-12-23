import UIKit

/// Keeps the photos handed in as proof. They stay on the phone, next to the saved hive,
/// and are deleted once the task they belong to is cleared (after about a month).
enum ProofPhotos {
    static var folder: URL {
        let dir = GameStore.defaultURL.deletingLastPathComponent().appendingPathComponent("Proofs", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Saves a scaled-down copy and returns its file name, or nil if it couldn't be written.
    static func save(_ image: UIImage, for taskID: UUID) -> String? {
        let longest = max(image.size.width, image.size.height)
        let scale = min(1, 1600 / max(1, longest))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        guard let data = small.jpegData(compressionQuality: 0.7) else { return nil }
        let name = taskID.uuidString + ".jpg"
        do {
            try data.write(to: folder.appendingPathComponent(name), options: .atomic)
            return name
        } catch {
            return nil
        }
    }

    static func image(named name: String) -> UIImage? {
        UIImage(contentsOfFile: folder.appendingPathComponent(name).path)
    }

    /// Deletes every photo the saved hive no longer points at.
    static func prune(keeping names: Set<String>) {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        for file in files where !names.contains(file) {
            try? FileManager.default.removeItem(at: folder.appendingPathComponent(file))
        }
    }
}
