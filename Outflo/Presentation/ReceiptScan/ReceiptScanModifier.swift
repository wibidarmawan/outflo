//
//  ReceiptScanModifier.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import PhotosUI
import SwiftUI

extension View {
    /// Captures a receipt from the chosen source, reads it, and hands over a draft.
    /// - Parameters:
    ///   - source: Set it to open the camera or the photo picker; it returns to nil when that closes.
    ///   - viewModel: Reads the captured images.
    ///   - onDraft: Runs once nothing is presented any more, so it can open a sheet.
    func receiptScan(
        source: Binding<ReceiptSource?>,
        viewModel: ReceiptScanViewModel,
        onDraft: @escaping (ReceiptDraft) -> Void
    ) -> some View {
        modifier(ReceiptScanModifier(source: source, viewModel: viewModel, onDraft: onDraft))
    }
}

/// Presents the document camera or the photo picker, then a progress overlay while the receipt is read.
private struct ReceiptScanModifier: ViewModifier {
    // MARK: - Constants

    /// The photo picker doesn't report when it has closed, and a sheet or alert opened before that can be dropped.
    private static let pickerDismissalTime: Duration = .milliseconds(700)

    // MARK: - Properties

    @Binding var source: ReceiptSource?
    @Bindable var viewModel: ReceiptScanViewModel
    let onDraft: (ReceiptDraft) -> Void
    @State private var cameraPages: [Data] = []
    @State private var pickedPhoto: PhotosPickerItem?
    @State private var isLoadingPhoto = false

    /// Creates the modifier.
    init(source: Binding<ReceiptSource?>, viewModel: ReceiptScanViewModel, onDraft: @escaping (ReceiptDraft) -> Void) {
        _source = source
        _viewModel = Bindable(viewModel)
        self.onDraft = onDraft
    }

    // MARK: - Body

    func body(content: Content) -> some View {
        content
            .overlay {
                if isLoadingPhoto || viewModel.isReading {
                    ReceiptReadingOverlay()
                }
            }
            .fullScreenCover(isPresented: isPresenting(.camera), onDismiss: readCameraPages) {
                DocumentCameraView { pages in
                    cameraPages = pages
                    source = nil
                }
                .ignoresSafeArea()
            }
            .photosPicker(isPresented: isPresenting(.photos), selection: $pickedPhoto, matching: .images)
            .onChange(of: pickedPhoto) { _, photo in
                guard let photo else { return }
                // Cleared at once, so the same photo can be picked again.
                pickedPhoto = nil
                Task { await read(photo) }
            }
            .alert("scan.error.image", isPresented: $viewModel.hasImageError) {
                Button("form.ok", role: .cancel) {}
            }
    }

    // MARK: - Actions

    /// Runs after the camera has closed: a sheet presented while the cover is still closing can be dropped.
    private func readCameraPages() {
        let pages = cameraPages
        cameraPages = []
        Task { await read(pages) }
    }

    private func read(_ photo: PhotosPickerItem) async {
        isLoadingPhoto = true
        defer { isLoadingPhoto = false }
        let pickerClosed = ContinuousClock.now + Self.pickerDismissalTime
        // A photo that fails to load becomes empty data, which the ViewModel reports as an image error.
        let image = (try? await photo.loadTransferable(type: Data.self)) ?? Data()
        try? await Task.sleep(until: pickerClosed)
        await read([image])
    }

    private func read(_ images: [Data]) async {
        guard let draft = await viewModel.read(images) else { return }
        onDraft(draft)
    }

    // MARK: - Bindings

    private func isPresenting(_ presentedSource: ReceiptSource) -> Binding<Bool> {
        Binding(
            get: { source == presentedSource },
            set: { isPresented in
                if !isPresented, source == presentedSource {
                    source = nil
                }
            }
        )
    }
}

/// Dims the screen and blocks taps while a receipt is being read.
private struct ReceiptReadingOverlay: View {
    // MARK: - Constants

    private static let dimOpacity = 0.4
    private static let cardCornerRadius: CGFloat = 20
    private static let cardPadding: CGFloat = 24

    // MARK: - Body

    var body: some View {
        ZStack {
            Color.black.opacity(Self.dimOpacity)
                .ignoresSafeArea()
            ProgressView("scan.reading")
                .controlSize(.large)
                .multilineTextAlignment(.center)
                .padding(Self.cardPadding)
                .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: Self.cardCornerRadius, style: .continuous))
                .padding(Self.cardPadding)
        }
        .accessibilityAddTraits(.isModal)
    }
}
