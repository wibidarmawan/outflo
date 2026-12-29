//
//  MoneyOwedRefusalAlert.swift
//  Outflo
//
//  Created by Wibi Darmawan on 29/12/26.
//

import SwiftUI

extension View {
    /// Says why a loan that was already repaid can't be deleted or changed.
    func moneyOwedRefusalAlert(isPresented: Binding<Bool>) -> some View {
        alert("moneyOwed.belowZero.title", isPresented: isPresented) {
            Button("form.ok", role: .cancel) {}
        } message: {
            Text("moneyOwed.belowZero.message")
        }
    }
}
