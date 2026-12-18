//
//  Item.swift
//  Outflo
//
//  Created by Wibi Darmawan on 18/12/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
