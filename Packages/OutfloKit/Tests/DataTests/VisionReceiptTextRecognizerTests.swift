//
//  VisionReceiptTextRecognizerTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import Data

@Suite struct VisionReceiptTextRecognizerTests {
    private let recognizer = VisionReceiptTextRecognizer()

    @Test func readsRowsFromImageData() async throws {
        let image = try ReceiptImage.png(lines: [
            ("TOKO MAJU JAYA", ""),
            ("TOTAL", "12.765"),
            ("TUNAI", "50.000"),
        ])
        let rows = try await recognizer.rows(in: image)
        #expect(rows.contains("TOTAL 12.765"))
        #expect(rows.contains("TUNAI 50.000"))
    }

    @Test func readsRowsOfTiltedImage() async throws {
        let image = try ReceiptImage.png(
            lines: [("JL. MELAWAI RAYA NO. 12 JAKARTA SELATAN", ""), ("ROTI TAWAR", "18.500"), ("TOTAL", "12.765"), ("TUNAI", "50.000"), ("KEMBALI", "37.235")],
            tiltDegrees: 2
        )
        let rows = try await recognizer.rows(in: image)
        #expect(rows.suffix(4) == ["ROTI TAWAR 18.500", "TOTAL 12.765", "TUNAI 50.000", "KEMBALI 37.235"])
    }

    @Test func invalidImageThrows() async {
        await #expect(throws: (any Error).self) {
            try await recognizer.rows(in: Data([0, 1, 2]))
        }
    }
}

/// Draws a synthetic receipt: labels on the left, amounts right-aligned.
private enum ReceiptImage {
    private static let width = 1600
    private static let margin: CGFloat = 80
    private static let lineHeight: CGFloat = 100
    private static let fontSize: CGFloat = 52

    static func png(lines: [(label: String, amount: String)], tiltDegrees: CGFloat = 0) throws -> Data {
        let height = Int(margin * 2 + lineHeight * CGFloat(lines.count))
        let context = try #require(CGContext(
            data: nil,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.translateBy(x: CGFloat(width) / 2, y: CGFloat(height) / 2)
        context.rotate(by: tiltDegrees * .pi / 180)
        context.translateBy(x: -CGFloat(width) / 2, y: -CGFloat(height) / 2)

        for (index, line) in lines.enumerated() {
            let baseline = CGFloat(height) - margin - lineHeight * CGFloat(index + 1) + (lineHeight - fontSize) / 2
            draw(line.label, in: context, baseline: baseline) { _ in margin }
            draw(line.amount, in: context, baseline: baseline) { CGFloat(width) - margin - $0 }
        }
        return try encode(#require(context.makeImage()))
    }

    private static func draw(
        _ text: String,
        in context: CGContext,
        baseline: CGFloat,
        startingAt start: (_ textWidth: CGFloat) -> CGFloat
    ) {
        let attributes: [NSAttributedString.Key: Any] = [
            NSAttributedString.Key(kCTFontAttributeName as String): CTFontCreateWithName("Helvetica" as CFString, fontSize, nil),
            NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(red: 0, green: 0, blue: 0, alpha: 1),
        ]
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: attributes))
        let textWidth = CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
        context.textPosition = CGPoint(x: start(textWidth), y: baseline)
        CTLineDraw(line, context)
    }

    private static func encode(_ image: CGImage) throws -> Data {
        let data = NSMutableData()
        let destination = try #require(
            CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil)
        )
        CGImageDestinationAddImage(destination, image, nil)
        try #require(CGImageDestinationFinalize(destination))
        return data as Data
    }
}
