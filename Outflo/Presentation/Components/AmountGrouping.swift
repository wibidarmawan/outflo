//
//  AmountGrouping.swift
//  Outflo
//
//  Created by Wibi Darmawan on 24/12/26.
//

import Domain
import SwiftUI

extension View {
    /// Groups the amount typed into a text field ("123,123") and keeps the caret between the same digits.
    /// - Parameters:
    ///   - text: the field's text, in the chosen language's number format.
    ///   - selection: the field's selection.
    func groupsAmount(text: Binding<String>, selection: Binding<TextSelection?>) -> some View {
        modifier(AmountGrouping(text: text, selection: selection))
    }
}

/// See `groupsAmount(text:selection:)`.
private struct AmountGrouping: ViewModifier {
    // MARK: - Properties

    @Binding var text: String
    @Binding var selection: TextSelection?
    @Environment(\.locale) private var locale

    // MARK: - Body

    func body(content: Content) -> some View {
        content
            .onChange(of: text) { previous, current in
                group(current, previous: previous)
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
}
