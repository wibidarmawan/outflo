//
//  RestorePreviewView.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import SwiftUI

/// The sheet that shows what a restore would replace and asks the owner to agree.
struct RestorePreviewView: View {
    // MARK: - Constants

    /// When a backup was made, such as "20 Dec 2026, 14:10".
    static let dateAndTime = Date.FormatStyle.dateTime.day().month(.abbreviated).year().hour().minute()
    /// Fits "Sekarang" and a count of five digits.
    private static let columnWidth: CGFloat = 80
    private static let buttonSpacing: CGFloat = 10
    private static let progressSpacing: CGFloat = 8
    private static let warningSpacing: CGFloat = 8
    /// Between the warnings and the buttons.
    private static let bottomSpacing: CGFloat = 16

    // MARK: - Properties

    /// The restore state this sheet shows and drives.
    let viewModel: RestoreViewModel
    /// What stays on screen while the sheet closes, when the view model's own preview is already gone.
    let lastPreview: RestorePreview
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        NavigationStack {
            List {
                countsSection
                    .surfaceRows()
            }
            .groundBackground()
            .navigationTitle(titleKey)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: Self.bottomSpacing) {
                    warnings
                    buttons
                }
                .padding()
                .background(Color(.ground))
            }
        }
        .interactiveDismissDisabled(viewModel.isWorking)
        .alert("restore.error.failed", isPresented: isShowingFailure) {
            Button("form.ok", role: .cancel) {}
        }
        .task {
            await viewModel.observeStoreChanges()
        }
        .onChange(of: viewModel.needsAnotherLook) { _, needsAnotherLook in
            if needsAnotherLook {
                announceChange()
            }
        }
    }

    // MARK: - Sections

    private var countsSection: some View {
        Section {
            columnTitles
            ForEach(RestoreRecordKind.allCases, id: \.self) { kind in
                countRow(kind)
            }
        } header: {
            Text("restore.backupFrom \(preview.backup.exportedAt.formatted(Self.dateAndTime.locale(locale)))")
                .foregroundStyle(Color(.inkSecondary))
        }
    }

    // MARK: - Rows

    /// Hidden from VoiceOver, because every row says its column names.
    private var columnTitles: some View {
        HStack {
            Spacer()
            if preview.currentCounts != nil {
                columnTitle("restore.column.now")
            }
            columnTitle("restore.column.file")
        }
        .accessibilityHidden(true)
    }

    private func columnTitle(_ key: LocalizedStringKey) -> some View {
        Text(key)
            .font(.subheadline)
            .foregroundStyle(Color(.inkSecondary))
            .lineLimit(1)
            .frame(width: Self.columnWidth, alignment: .trailing)
    }

    private func countRow(_ kind: RestoreRecordKind) -> some View {
        HStack {
            Text(kind.titleKey)
            Spacer()
            if let currentCounts = preview.currentCounts {
                countText(kind.count(in: currentCounts))
            }
            countText(kind.count(in: preview.backupCounts))
        }
        .foregroundStyle(Color(.ink))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(kind.titleKey))
        .accessibilityValue(Text(verbatim: spokenCounts(of: kind)))
    }

    private func countText(_ count: Int) -> some View {
        Text(count, format: .number)
            .fontWeight(.semibold)
            .monospacedDigit()
            .frame(width: Self.columnWidth, alignment: .trailing)
    }

    // MARK: - Warnings

    /// What the owner loses, pinned above the buttons so it can't be scrolled out of sight.
    @ViewBuilder
    private var warnings: some View {
        if viewModel.needsAnotherLook || preview.currentCounts != nil {
            VStack(alignment: .leading, spacing: Self.warningSpacing) {
                if viewModel.needsAnotherLook {
                    NeedsCheckLabel("restore.changed")
                }
                if preview.currentCounts != nil {
                    if preview.missingCount > 0 {
                        NeedsCheckLabel("restore.missing \(preview.missingCount)")
                    }
                    Text("restore.edits")
                }
            }
            .labelStyle(CompactLabelStyle())
            .font(.subheadline)
            .foregroundStyle(Color(.ink))
            // As many lines as the text needs, never cut off.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - Buttons

    private var buttons: some View {
        VStack(spacing: Self.buttonSpacing) {
            confirmButton
            Button(role: .cancel) {
                viewModel.cancel()
            } label: {
                Text("form.cancel")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(Color(.ink))
        }
        .controlSize(.large)
        .disabled(viewModel.isWorking)
    }

    /// Red when it replaces data, the accent when there is none to lose.
    @ViewBuilder
    private var confirmButton: some View {
        // Kept from this rendering: the owner agrees to the numbers on screen, not to newer ones.
        let shown = preview
        if shown.currentCounts != nil {
            Button(role: .destructive) {
                confirm(shown)
            } label: {
                confirmLabel("restore.replaceAll", color: .white)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        } else {
            Button {
                confirm(shown)
            } label: {
                // On the accent fill the title takes the background color.
                confirmLabel("restore.confirm", color: Color(.ground))
            }
            .buttonStyle(.borderedProminent)
        }
    }

    /// - Parameter color: the title's color on the button's fill; a disabled button has no such fill.
    private func confirmLabel(_ key: LocalizedStringKey, color: Color) -> some View {
        HStack(spacing: Self.progressSpacing) {
            if viewModel.isWorking {
                ProgressView()
            }
            Text(key)
                .fontWeight(.semibold)
                .foregroundStyle(viewModel.isWorking ? Color(.inkSecondary) : color)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Actions

    private func confirm(_ shown: RestorePreview) {
        Task { await viewModel.confirm(shown) }
    }

    /// Says that the numbers changed; high priority, so the button's own changes don't cut it off.
    private func announceChange() {
        var message = AttributedString(Localizer.string("restore.changed", language: AppLanguage(locale: locale)))
        message.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(message).post()
    }

    // MARK: - Text

    private var titleKey: LocalizedStringKey {
        switch viewModel.origin {
        case .file: "restore.title"
        case .safetyCopy: "restore.previous.title"
        }
    }

    /// The row's numbers with their column names, such as "Now 148, In file 131".
    private func spokenCounts(of kind: RestoreRecordKind) -> String {
        var parts: [String] = []
        if let currentCounts = preview.currentCounts {
            parts.append(spokenCount(kind.count(in: currentCounts), columnKey: "restore.column.now"))
        }
        parts.append(spokenCount(kind.count(in: preview.backupCounts), columnKey: "restore.column.file"))
        return parts.joined(separator: ", ")
    }

    private func spokenCount(_ count: Int, columnKey: String) -> String {
        let column = Localizer.string(columnKey, language: AppLanguage(locale: locale))
        return "\(column) \(count.formatted(.number.locale(locale)))"
    }

    // MARK: - State

    /// Always the latest numbers while the sheet is open.
    private var preview: RestorePreview {
        viewModel.preview ?? lastPreview
    }

    /// Only a failed restore shows over the sheet; `RestoreFlowModifier` shows why a backup couldn't be opened.
    private var isShowingFailure: Binding<Bool> {
        Binding(
            get: { viewModel.failure == .notRestored },
            set: { isPresented in
                if !isPresented {
                    viewModel.failure = nil
                }
            }
        )
    }
}
