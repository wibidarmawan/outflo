//
//  DataSection.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// Settings' Data section: exports everything to a file, says when that last happened, and restores data.
struct DataSection: View {
    // MARK: - Properties

    /// The export state this section shows and drives.
    let viewModel: ExportViewModel
    /// Opens the backups to restore.
    let restoreViewModel: RestoreViewModel
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        Section {
            Group {
                Button {
                    Task { await viewModel.prepare() }
                } label: {
                    exportLabel
                }
                Button {
                    restoreViewModel.isShowingImporter = true
                } label: {
                    titleLine("restore.fromFile", isInProgress: restoreViewModel.opening == .file)
                }
                if let safetyCopySavedAt = viewModel.safetyCopySavedAt {
                    Button {
                        Task { await restoreViewModel.openSafetyCopy() }
                    } label: {
                        safetyCopyLabel(savedAt: safetyCopySavedAt)
                    }
                }
            }
            .disabled(!isEnabled)
        } header: {
            Text("settings.section.data")
                .foregroundStyle(Color(.inkSecondary))
        } footer: {
            Text("backup.footer")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    // MARK: - Subviews

    private var exportLabel: some View {
        VStack(alignment: .leading) {
            titleLine("backup.export", isInProgress: viewModel.isPreparing)
            lastExportedLine
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private func safetyCopyLabel(savedAt: Date) -> some View {
        VStack(alignment: .leading) {
            titleLine("restore.previous", isInProgress: restoreViewModel.opening == .safetyCopy)
            Text("restore.previous.savedAt \(savedAt.formatted(RestorePreviewView.dateAndTime.locale(locale)))")
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    private func titleLine(_ key: LocalizedStringKey, isInProgress: Bool) -> some View {
        HStack {
            Text(key)
            Spacer()
            if isInProgress {
                ProgressView()
            }
        }
    }

    @ViewBuilder
    private var lastExportedLine: some View {
        if let lastExportedAt = viewModel.lastExportedAt {
            HStack {
                Text("backup.lastExported")
                Spacer()
                Text(lastExportedAt, format: .dateTime.day().month(.abbreviated).year())
            }
        } else {
            Text("backup.neverExported")
        }
    }

    // MARK: - State

    /// False while an export is prepared or a backup is opened: each ends in a screen of its own, and only one can show.
    private var isEnabled: Bool {
        viewModel.isAvailable && restoreViewModel.isAvailable && !viewModel.isPreparing && !restoreViewModel.isWorking
    }
}
