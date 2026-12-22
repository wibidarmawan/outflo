//
//  DocumentCameraView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import os
import SwiftUI
import UIKit
import VisionKit

/// The system document scanner, which crops and straightens each page. The one place Outflo wraps UIKit.
struct DocumentCameraView: UIViewControllerRepresentable {
    // MARK: - Constants

    private static let jpegQuality: CGFloat = 0.9

    // MARK: - Properties

    /// False where there is no camera, such as the Simulator.
    static var isAvailable: Bool {
        VNDocumentCameraViewController.isSupported
    }

    /// Called once with a JPEG per page, or with nothing when the owner cancels or the camera fails.
    let onFinish: ([Data]) -> Void

    /// Creates the scanner.
    init(onFinish: @escaping ([Data]) -> Void) {
        self.onFinish = onFinish
    }

    // MARK: - UIViewControllerRepresentable

    func makeCoordinator() -> Coordinator {
        Coordinator(onFinish: onFinish)
    }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    /// The scanner has nothing to update from SwiftUI.
    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    // MARK: - Coordinator

    /// Turns the scanner's delegate calls into one `onFinish`.
    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "DocumentCameraView")

        private let onFinish: ([Data]) -> Void

        init(onFinish: @escaping ([Data]) -> Void) {
            self.onFinish = onFinish
        }

        func documentCameraViewController(
            _ controller: VNDocumentCameraViewController,
            didFinishWith scan: VNDocumentCameraScan
        ) {
            let pages = (0..<scan.pageCount).compactMap { index in
                // Frees each full-size page before the next one is opened.
                autoreleasepool {
                    scan.imageOfPage(at: index).jpegData(compressionQuality: DocumentCameraView.jpegQuality)
                }
            }
            onFinish(pages)
        }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) {
            onFinish([])
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: any Error) {
            Self.logger.error("Document camera failed: \(error.localizedDescription, privacy: .public)")
            onFinish([])
        }
    }
}
