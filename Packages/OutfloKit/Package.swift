// swift-tools-version: 6.2
//
//  Package.swift
//  OutfloKit
//
//  Created by Wibi Darmawan on 18/12/26.
//

import PackageDescription

let package = Package(
    name: "OutfloKit",
    platforms: [
        .iOS("27.0"),
        .macOS("27.0"),
    ],
    products: [
        .library(name: "Domain", targets: ["Domain"]),
        .library(name: "Data", targets: ["Data"]),
    ],
    targets: [
        .target(name: "Domain"),
        .target(name: "Data", dependencies: ["Domain"]),
        .testTarget(name: "DomainTests", dependencies: ["Domain"]),
        .testTarget(name: "DataTests", dependencies: ["Data"]),
    ],
    swiftLanguageModes: [.v6]
)
