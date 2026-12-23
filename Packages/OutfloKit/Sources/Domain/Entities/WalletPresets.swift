//
//  WalletPresets.swift
//  Domain
//
//  Created by Wibi Darmawan on 19/12/26.
//

import Foundation

/// A ready-made wallet the owner can add in one tap.
public struct WalletPreset: Equatable, Sendable {
    public let key: String
    public let name: String
    public let type: WalletType
    public let colorKey: CategoryColorKey
    public let symbolName: String
    public let sourceAppNames: [String]
}

/// The built-in wallet presets.
public enum WalletPresets {
    private static let bankSymbol = "building.columns.fill"
    private static let ewalletSymbol = "wallet.bifold.fill"
    private static let cashSymbol = "banknote.fill"

    /// The color and symbol of a wallet that matches no preset.
    public static let otherStyle: (colorKey: CategoryColorKey, symbolName: String) = (.teal, "creditcard.fill")

    /// The BCA preset: the wallet myBCA transactions belong to.
    public static let bca = bank("bca", "BCA", .blue, ["myBCA"])

    /// Every preset, in display order.
    public static let all: [WalletPreset] = [
        bca,
        bank("mandiri", "Mandiri", .yellow, ["Livin' by Mandiri"]),
        bank("bri", "BRI", .indigo, ["BRImo"]),
        bank("bni", "BNI", .orange, ["wondr by BNI", "BNI Mobile Banking"]),
        bank("jago", "Jago", .purple, ["Jago"]),
        bank("seabank", "SeaBank", .pink, ["SeaBank"]),
        bank("blu", "blu", .teal, ["blu"]),
        ewallet("gopay", "GoPay", .green, ["GoPay", "Gojek"]),
        ewallet("ovo", "OVO", .purple, ["OVO"]),
        ewallet("dana", "DANA", .blue, ["DANA"]),
        ewallet("shopeepay", "ShopeePay", .orange, ["Shopee"]),
        ewallet("bliblipay", "BlibliPay", .sky, ["Blibli"]),
        WalletPreset(key: "cash", name: "Cash", type: .cash, colorKey: .green, symbolName: cashSymbol, sourceAppNames: [])
    ]

    /// The preset with `key`, or nil.
    /// - Parameter key: The preset key, e.g. "gopay".
    public static func preset(key: String) -> WalletPreset? {
        all.first { $0.key == key }
    }

    private static func bank(_ key: String, _ name: String, _ color: CategoryColorKey, _ apps: [String]) -> WalletPreset {
        WalletPreset(key: key, name: name, type: .bank, colorKey: color, symbolName: bankSymbol, sourceAppNames: apps)
    }

    private static func ewallet(_ key: String, _ name: String, _ color: CategoryColorKey, _ apps: [String]) -> WalletPreset {
        WalletPreset(key: key, name: name, type: .ewallet, colorKey: color, symbolName: ewalletSymbol, sourceAppNames: apps)
    }
}
