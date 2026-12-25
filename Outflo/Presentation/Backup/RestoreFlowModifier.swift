//
//  RestoreFlowModifier.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI
import UniformTypeIdentifiers

extension View {
    /// Presents everything a restore needs: the file picker, the summary sheet, and the messages about how it went.
    /// - Parameters:
    ///   - viewModel: opens the picker or a backup, and restores it.
    ///   - onRestored: runs after a restore, once the summary sheet has closed.
    func restoreFlow(viewModel: RestoreViewModel, onRestored: @escaping @MainActor () async -> Void) -> some View {
        modifier(RestoreFlowModifier(viewModel: viewModel, onRestored: onRestored))
    }
}

/// The screens of one restore, from picking a file to "Data restored."
private struct RestoreFlowModifier: ViewModifier {
    // MARK: - Types

    /// The previewed backup; its id never changes, so new numbers update the open sheet instead of opening another.
    private struct ShownPreview: Identifiable {
        let preview: RestorePreview
        let id = 0
    }

    // MARK: - Constants

    /// The file picker doesn't report when it has closed, and a sheet or alert opened before that can be dropped.
    private static let pickerDismissalTime: Duration = .milliseconds(700)

    // MARK: - Properties

    @Bindable var viewModel: RestoreViewModel
    let onRestored: @MainActor () async -> Void
    @State private var isShowingDone = false

    // MARK: - Body

    func body(content: Content) -> some View {
        content
            // Cancelling only closes the picker, without calling this.
            .fileImporter(isPresented: $viewModel.isShowingImporter, allowedContentTypes: [.json]) { result in
                // Immediate, so the rows are disabled before the owner can tap another.
                Task.immediate {
                    await viewModel.openFile(result) {
                        try? await Task.sleep(for: Self.pickerDismissalTime)
                    }
                }
            }
            .sheet(item: shownPreview, onDismiss: finishIfRestored) { shown in
                RestorePreviewView(viewModel: viewModel, lastPreview: shown.preview)
                    .limitedTextSize()
            }
            .alert(openingFailure?.messageKey ?? "restore.error.cannotOpen", isPresented: isShowingOpeningFailure) {
                Button("form.ok", role: .cancel) {}
            }
            .alert("restore.done", isPresented: $isShowingDone) {
                Button("form.ok", role: .cancel) {
                    viewModel.finish()
                }
            }
    }

    // MARK: - Actions

    /// Waits for the sheet to close, because an alert can't show while it does.
    private func finishIfRestored() {
        guard viewModel.hasRestored else {
            return
        }
        isShowingDone = true
        Task { await onRestored() }
    }

    // MARK: - State

    /// Why a backup couldn't be opened; a failed restore shows over the summary sheet instead.
    private var openingFailure: RestoreViewModel.Failure? {
        viewModel.failure == .notRestored ? nil : viewModel.failure
    }

    // MARK: - Bindings

    private var shownPreview: Binding<ShownPreview?> {
        Binding(
            get: { viewModel.preview.map(ShownPreview.init) },
            set: { shown in
                if shown == nil {
                    viewModel.cancel()
                }
            }
        )
    }

    private var isShowingOpeningFailure: Binding<Bool> {
        Binding(
            get: { openingFailure != nil },
            set: { isPresented in
                if !isPresented {
                    viewModel.failure = nil
                }
            }
        )
    }
}

// MARK: - Messages

private extension RestoreViewModel.Failure {
    /// What the owner is told.
    var messageKey: LocalizedStringKey {
        switch self {
        case .unreadable: "restore.error.unreadable"
        case .newerVersion: "restore.error.newer"
        case .cannotOpen: "restore.error.cannotOpen"
        case .notRestored: "restore.error.failed"
        }
    }
}
