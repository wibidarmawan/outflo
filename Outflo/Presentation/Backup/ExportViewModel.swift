//
//  ExportViewModel.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Observation
import os

/// State for exporting all data to a file from Settings.
@Observable
@MainActor
final class ExportViewModel {
    // MARK: - State

    /// False when the data store failed to open: the file would be empty but look like a backup.
    let isAvailable: Bool
    /// When data was last saved to a file; nil if it never was.
    private(set) var lastExportedAt: Date?
    /// When the data from before the last restore was kept; nil when there is none to bring back.
    private(set) var safetyCopySavedAt: Date?
    /// The file for the save screen; nil while that screen is closed.
    private(set) var document: ExportDocument?
    /// True while the file is being built.
    private(set) var isPreparing = false
    /// Shows the save screen; closing it lets go of the document.
    var isShowingExporter = false {
        didSet {
            if !isShowingExporter {
                document = nil
            }
        }
    }
    /// Shows that the export failed.
    var isShowingFailure = false

    @ObservationIgnored private let exportBackup: ExportBackup
    @ObservationIgnored private let recordExport: RecordExport
    @ObservationIgnored private let getBackupStatus: GetBackupStatus
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private let now: @Sendable () -> Date
    private static let filenamePrefix = "Outflo"
    private static let logger = Logger(subsystem: "com.wibisono.Outflo", category: "ExportViewModel")

    // MARK: - Init

    /// Creates the view model.
    /// - Parameter calendar: its time zone decides the day in the filename.
    init(
        exportBackup: ExportBackup,
        recordExport: RecordExport,
        getBackupStatus: GetBackupStatus,
        storeFailed: Bool,
        calendar: Calendar,
        now: @escaping @Sendable () -> Date
    ) {
        self.exportBackup = exportBackup
        self.recordExport = recordExport
        self.getBackupStatus = getBackupStatus
        self.calendar = calendar
        self.now = now
        isAvailable = !storeFailed
    }

    // MARK: - Filename

    /// The suggested name without its extension, such as "Outflo 2026-12-25" in every language and calendar.
    var filename: String {
        let day = now().formatted(Date.ISO8601FormatStyle(timeZone: calendar.timeZone).year().month().day())
        return "\(Self.filenamePrefix) \(day)"
    }

    // MARK: - Actions

    /// Reloads when data was last exported and when the safety copy was made.
    func load() {
        let status = getBackupStatus()
        lastExportedAt = status.lastExportedAt
        safetyCopySavedAt = status.safetyCopySavedAt
    }

    /// Builds a file with the data as it is now, then shows the save screen.
    func prepare() async {
        guard isAvailable, !isPreparing, !isShowingExporter else {
            return
        }
        isPreparing = true
        defer { isPreparing = false }
        do {
            document = ExportDocument(contents: try await exportBackup())
            isShowingExporter = true
        } catch {
            fail(with: error)
        }
    }

    /// Records the export once the file is saved, or shows that saving failed.
    func finish(_ result: Result<URL, any Error>) {
        switch result {
        case .success:
            recordExport()
            load()
        case .failure(let error):
            fail(with: error)
        }
    }

    private func fail(with error: any Error) {
        Self.logger.error("Export failed: \(error.localizedDescription, privacy: .public)")
        isShowingFailure = true
    }
}
