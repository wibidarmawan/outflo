//
//  FormFieldRow.swift
//  Outflo
//
//  Created by Wibi Darmawan on 25/12/26.
//

import SwiftUI

/// A text field under its caption; a tap on the caption starts typing too.
struct FormFieldRow<Field: View>: View {
    // MARK: - Properties

    let captionKey: LocalizedStringKey
    let focus: FocusState<Bool>.Binding
    @ViewBuilder let field: () -> Field

    // MARK: - Body

    var body: some View {
        VStack(alignment: .leading, spacing: FormCaption.spacing) {
            FormCaption(captionKey)
            field()
                .focused(focus)
                .fontWeight(.semibold)
                .foregroundStyle(Color(.ink))
        }
        .contentShape(.rect)
        .onTapGesture { focus.wrappedValue = true }
    }
}

/// The small title above a form control. VoiceOver reads the control's own title instead.
struct FormCaption: View {
    // MARK: - Constants

    /// Between a field's caption and its content.
    static let spacing: CGFloat = 4

    // MARK: - Properties

    private let key: LocalizedStringKey

    /// Creates the caption.
    init(_ key: LocalizedStringKey) {
        self.key = key
    }

    // MARK: - Body

    var body: some View {
        Text(key)
            .font(.subheadline)
            .foregroundStyle(Color(.inkSecondary))
            .accessibilityHidden(true)
    }
}
