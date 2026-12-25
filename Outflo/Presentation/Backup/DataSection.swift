//
//  DataSection.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// Settings' Data section: exports everything to a file and says when that last happened.
struct DataSection: View {
    // MARK: - Properties

    /// The export state this section shows and drives.
    let viewModel: ExportViewModel

    // MARK: - Body

    var body: some View {
        Section {
            Button {
                Task { await viewModel.prepare() }
            } label: {
                exportLabel
            }
            .disabled(!viewModel.isAvailable || viewModel.isPreparing)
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
            HStack {
                Text("backup.export")
                Spacer()
                if viewModel.isPreparing {
                    ProgressView()
                }
            }
            lastExportedLine
                .font(.subheadline)
                .foregroundStyle(Color(.inkSecondary))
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
}
