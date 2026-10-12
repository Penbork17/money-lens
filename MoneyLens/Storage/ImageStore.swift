import UIKit

enum ImageStoreError: Error {
    case encodingFailed
}

struct ImageStore {
    let directory: URL

    init(directory: URL? = nil) {
        if let directory {
            self.directory = directory
        } else {
            let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            self.directory = documents.appendingPathComponent("Receipts", isDirectory: true)
        }
    }

    func url(for filename: String) -> URL {
        directory.appendingPathComponent(filename)
    }

    @discardableResult
    func save(_ image: UIImage, filename: String) throws -> String {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        guard let data = image.jpegData(compressionQuality: 0.8) else {
            throw ImageStoreError.encodingFailed
        }
        try data.write(to: url(for: filename), options: .atomic)
        return filename
    }

    func load(filename: String) -> UIImage? {
        UIImage(contentsOfFile: url(for: filename).path)
    }

    func delete(filename: String) throws {
        let fileURL = url(for: filename)
        guard FileManager.default.fileExists(atPath: fileURL.path) else { return }
        try FileManager.default.removeItem(at: fileURL)
    }

    /// Deletes the image files of the oldest receipts beyond `keeping`, nullifying their
    /// `imageFilename`. Never deletes the `Receipt` or its `LineItem`s. `keeping == 0` keeps forever.
    func rotate(keeping: Int, receipts: [Receipt]) throws {
        guard keeping > 0 else { return }
        let withImages = receipts.compactMap { receipt -> (receipt: Receipt, filename: String)? in
            receipt.imageFilename.map { (receipt, $0) }
        }
        let oldestFirst = withImages.sorted { $0.receipt.date < $1.receipt.date }
        for entry in oldestFirst.dropLast(keeping) {
            try delete(filename: entry.filename)
            entry.receipt.imageFilename = nil
        }
    }
}
