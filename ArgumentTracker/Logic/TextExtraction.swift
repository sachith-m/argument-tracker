// TextExtraction.swift
// On-device helpers: handwriting → text (Vision) and uploaded files → text (PDFKit / Foundation).
// Technical Requirement 6 says handwriting must be converted to text or supplemented with typed keywords;
// we support both. Everything runs locally, so it works offline at tournaments.
// AI attribution: written with Claude Code (Anthropic), reviewed by the Argument Tracker team.

import Foundation
import PDFKit
import PencilKit
import UIKit
import UniformTypeIdentifiers
import Vision

enum HandwritingRecognizer {
    /// Renders the PencilKit drawing on white and runs Apple's on-device text recognizer.
    @MainActor
    static func recognize(_ data: Data) async -> String {
        guard let drawing = try? PKDrawing(data: data), !drawing.strokes.isEmpty else { return "" }
        let bounds = drawing.bounds.insetBy(dx: -24, dy: -24)
        guard bounds.width > 1, bounds.height > 1 else { return "" }

        let traits = UITraitCollection(userInterfaceStyle: .light)
        var ink = UIImage()
        traits.performAsCurrent {
            ink = drawing.image(from: bounds, scale: 2)
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: bounds.size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: bounds.size))
            ink.draw(in: CGRect(origin: .zero, size: bounds.size))
        }
        guard let cgImage = image.cgImage else { return "" }

        return await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
            do {
                try handler.perform([request])
            } catch {
                return ""
            }
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            return lines.joined(separator: " ")
        }.value
    }
}

enum DocumentTextExtractor {
    static let supportedTypes: [UTType] = {
        var types: [UTType] = [.pdf, .plainText, .utf8PlainText, .text, .rtf]
        if let markdown = UTType(filenameExtension: "md") { types.append(markdown) }
        return types
    }()

    enum ExtractionError: LocalizedError {
        case unreadable
        case noText

        var errorDescription: String? {
            switch self {
            case .unreadable: return "That file couldn't be opened."
            case .noText: return "No selectable text was found. Scanned PDFs need to be run through OCR first."
            }
        }
    }

    static func extract(from url: URL) throws -> String {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension.lowercased()
        var text = ""
        if ext == "pdf" {
            guard let pdf = PDFDocument(url: url) else { throw ExtractionError.unreadable }
            var pages: [String] = []
            for index in 0..<pdf.pageCount {
                if let page = pdf.page(at: index)?.string { pages.append(page) }
            }
            text = pages.joined(separator: "\n\n")
        } else if ext == "rtf" {
            guard let attributed = try? NSAttributedString(
                url: url,
                options: [.documentType: NSAttributedString.DocumentType.rtf],
                documentAttributes: nil
            ) else { throw ExtractionError.unreadable }
            text = attributed.string
        } else {
            guard let data = try? Data(contentsOf: url) else { throw ExtractionError.unreadable }
            text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) ?? ""
        }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ExtractionError.noText }
        return trimmed
    }
}
