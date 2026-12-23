//
//  AmountField.swift
//  Outflo
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Domain
import SwiftUI

/// A large, centered rupiah amount to type, grouped while typing ("123,123").
/// A long one shrinks to half its size, then scrolls.
struct AmountField: View {
    // MARK: - Constants

    private static let spacing: CGFloat = 8
    private static let minimumScale: CGFloat = 0.5
    /// Room for the insertion point beside the digits.
    private static let caretRoom: CGFloat = 6

    // MARK: - Properties

    /// The amount as typed, in the chosen language's number format.
    @Binding var text: String
    /// Whether the keyboard types into this field.
    let isFocused: FocusState<Bool>.Binding
    /// What VoiceOver calls the field.
    var labelKey: LocalizedStringKey = "form.amount"
    @ScaledMetric(relativeTo: .largeTitle) private var fontSize: CGFloat = 60
    /// The width left for the digits, and the width they want at full size.
    @State private var availableWidth: CGFloat = 0
    @State private var fullWidth: CGFloat = 0
    /// The caret, so grouping can keep it between the same digits.
    @State private var selection: TextSelection?
    @Environment(\.locale) private var locale

    // MARK: - Body

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Self.spacing) {
            Text(verbatim: "Rp")
                .font(.title2)
                .foregroundStyle(Color(.inkSecondary))
                .accessibilityHidden(true)
            field
        }
        .frame(maxWidth: .infinity)
        .background { measurements }
        // The field is only as wide as its digits, so the whole row takes the tap.
        .contentShape(.rect)
        .onTapGesture { isFocused.wrappedValue = true }
    }

    // MARK: - Subviews

    private var field: some View {
        TextField("form.amount.placeholder", text: $text, selection: $selection)
            .keyboardType(.decimalPad)
            .focused(isFocused)
            .accessibilityLabel(Text(labelKey))
            .multilineTextAlignment(.center)
            .font(font(size: fontSize * scale))
            .foregroundStyle(Color(.ink))
            .frame(width: fieldWidth)
            .onChange(of: text) { previous, current in
                group(current, previous: previous)
            }
    }

    /// The same row, invisible and at full size: "Rp" beside flexible space, and the digits alone.
    private var measurements: some View {
        ZStack {
            HStack(spacing: Self.spacing) {
                Text(verbatim: "Rp")
                    .font(.title2)
                Color.clear
                    .onGeometryChange(for: CGFloat.self, of: \.size.width) { availableWidth = $0 }
            }
            digits
                .font(font(size: fontSize))
                .fixedSize()
                .onGeometryChange(for: CGFloat.self, of: \.size.width) { fullWidth = $0 }
                .frame(width: 0, height: 0)
        }
        .hidden()
    }

    @ViewBuilder
    private var digits: some View {
        if text.isEmpty {
            Text("form.amount.placeholder")
        } else {
            Text(verbatim: text)
        }
    }

    // MARK: - Actions

    /// Adds the separators and keeps the caret between the same digits.
    private func group(_ current: String, previous: String) {
        let language = AppLanguage(locale: locale)
        let grouped = AmountInput.grouped(current, previous: previous, language: language)
        guard grouped != current else {
            return
        }
        let caret = AmountInput.caretOffset(caretOffset(in: current), in: current, movedTo: grouped, language: language)
        text = grouped
        selection = TextSelection(insertionPoint: grouped.index(grouped.startIndex, offsetBy: caret))
    }

    /// The caret's offset in `current`; its end when the selection is unknown.
    private func caretOffset(in current: String) -> Int {
        guard case .selection(let range) = selection?.indices, range.upperBound <= current.endIndex else {
            return current.count
        }
        return current.distance(from: current.startIndex, to: range.upperBound)
    }

    // MARK: - Helpers

    private func font(size: CGFloat) -> Font {
        .system(size: size, weight: .bold).monospacedDigit()
    }

    private var scale: CGFloat {
        guard fullWidth > 0, availableWidth > 0 else {
            return 1
        }
        return min(1, max(Self.minimumScale, (availableWidth - Self.caretRoom) / fullWidth))
    }

    private var fieldWidth: CGFloat? {
        guard fullWidth > 0, availableWidth > 0 else {
            return nil
        }
        return min(availableWidth, fullWidth * scale + Self.caretRoom)
    }
}
