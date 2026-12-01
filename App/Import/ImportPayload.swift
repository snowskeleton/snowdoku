import CoreTransferable
import Foundation
import UniformTypeIdentifiers

/// Something pasted or dropped on the import screen: an image (a screenshot, a photo) or text
/// (81 digits). Images come first, so a copied picture wins over its file name.
struct ImportPayload: Transferable {
    enum Content {
        case image(Data)
        case text(String)
    }

    let content: Content

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(importedContentType: .image) { ImportPayload(content: .image($0)) }
        ProxyRepresentation(importing: { (text: String) in ImportPayload(content: .text(text)) })
    }
}
