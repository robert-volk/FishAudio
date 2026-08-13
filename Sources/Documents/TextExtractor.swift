import Foundation
import PDFKit

/// Pulls plain text out of the file types this app accepts. Deliberately
/// small: PDF via PDFKit, plain reads for text-ish formats, NSAttributedString
/// for RTF. No DOCX support — Apple ships no built-in DOCX reader, and
/// pulling in a third-party parser for one file type isn't worth the
/// dependency for a personal app.
enum TextExtractor {
    enum ExtractError: LocalizedError {
        case unsupportedType(String)
        case empty

        var errorDescription: String? {
            switch self {
            case .unsupportedType(let ext):
                return "Can't read .\(ext) files — try PDF, TXT, MD, CSV, or RTF."
            case .empty:
                return "That document has no readable text in it."
            }
        }
    }

    static func extractText(from url: URL) throws -> String {
        let text: String
        switch url.pathExtension.lowercased() {
        case "pdf":
            text = try extractPDF(url)
        case "txt", "md", "csv":
            text = try readPlainText(url)
        case "rtf":
            text = try extractRTF(url)
        default:
            throw ExtractError.unsupportedType(url.pathExtension)
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ExtractError.empty }
        return trimmed
    }

    private static func extractPDF(_ url: URL) throws -> String {
        guard let document = PDFDocument(url: url) else { throw ExtractError.empty }
        var pages: [String] = []
        for i in 0..<document.pageCount {
            if let page = document.page(at: i), let pageText = page.string {
                pages.append(pageText)
            }
        }
        return pages.joined(separator: "\n\n")
    }

    private static func readPlainText(_ url: URL) throws -> String {
        if let text = try? String(contentsOf: url, encoding: .utf8) {
            return text
        }
        var usedEncoding: String.Encoding = .utf8
        return (try? String(contentsOf: url, usedEncoding: &usedEncoding)) ?? ""
    }

    private static func extractRTF(_ url: URL) throws -> String {
        let data = try Data(contentsOf: url)
        let attributed = try NSAttributedString(
            data: data,
            options: [.documentType: NSAttributedString.DocumentType.rtf],
            documentAttributes: nil
        )
        return attributed.string
    }
}
