//
//  ReceiptScanViewModelTests.swift
//  OutfloTests
//
//  Created by Wibi Darmawan on 22/12/26.
//

import Data
import Domain
import Foundation
import Testing
@testable import Outflo

/// Returns the same rows for every image, or throws when it has none. It can hold back its answer.
private struct StubReceiptTextRecognizer: ReceiptTextRecognizing {
    struct Failure: Error {}

    var rows: [String]?
    /// When set, reading waits until this stream finishes.
    var hold: AsyncStream<Void>?

    func rows(in image: Data) async throws -> [String] {
        if let hold {
            for await _ in hold {}
        }
        guard let rows else { throw Failure() }
        return rows
    }
}

@MainActor
@Suite struct ReceiptScanViewModelTests {
    // MARK: - Fixtures

    /// A PNG of one pixel.
    private static let pngText =
        "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="

    private let png: Data

    init() throws {
        png = try #require(Data(base64Encoded: Self.pngText))
    }

    private func makeViewModel(rows: [String]?, hold: AsyncStream<Void>? = nil) throws -> ReceiptScanViewModel {
        let defaults = try #require(UserDefaults(suiteName: "test-\(UUID())"))
        let container = AppContainer(
            store: try OutfloStore.makeContainer(inMemory: true),
            defaults: defaults,
            receiptTextRecognizer: StubReceiptTextRecognizer(rows: rows, hold: hold)
        )
        return container.makeReceiptScanViewModel()
    }

    // MARK: - Reading

    @Test func readReturnsDraftWithFirstPage() async throws {
        let viewModel = try makeViewModel(rows: ["WARUNG BU TINI", "TOTAL 45.000"])

        let draft = try #require(await viewModel.read([png, Data([1])]))

        #expect(draft.imageData == png)
        #expect(draft.suggestion.amount == 45_000)
        #expect(draft.suggestion.store == "WARUNG BU TINI")
        #expect(!viewModel.isReading)
        #expect(!viewModel.hasImageError)
    }

    @Test func unreadableTextStillReturnsDraft() async throws {
        let viewModel = try makeViewModel(rows: nil)

        let draft = try #require(await viewModel.read([png]))

        #expect(draft.suggestion.amount == nil)
        #expect(draft.suggestion.store == nil)
        #expect(!viewModel.hasImageError)
    }

    @Test(arguments: [Data(), Data([0, 1, 2])])
    func invalidImageSetsError(image: Data) async throws {
        let viewModel = try makeViewModel(rows: ["TOTAL 45.000"])
        #expect(await viewModel.read([image]) == nil)
        #expect(viewModel.hasImageError)
        #expect(!viewModel.isReading)
    }

    @Test func cancelledCameraDoesNothing() async throws {
        let viewModel = try makeViewModel(rows: ["TOTAL 45.000"])
        #expect(await viewModel.read([]) == nil)
        #expect(!viewModel.hasImageError)
    }

    @Test func secondReadIsRefusedWhileReading() async throws {
        let (hold, release) = AsyncStream<Void>.makeStream()
        let viewModel = try makeViewModel(rows: ["TOTAL 45.000"], hold: hold)
        let image = png
        let firstRead = Task { await viewModel.read([image]) }
        while !viewModel.isReading {
            await Task.yield()
        }

        #expect(await viewModel.read([image]) == nil)
        #expect(viewModel.isReading)
        #expect(viewModel.isBusy)

        release.finish()
        #expect(await firstRead.value?.suggestion.amount == 45_000)
        #expect(!viewModel.isReading)
        #expect(!viewModel.isBusy)
    }

    @Test func loadingPhotoCountsAsBusy() async throws {
        let viewModel = try makeViewModel(rows: [])
        viewModel.isLoadingPhoto = true
        #expect(viewModel.isBusy)
    }

    // MARK: - Permission

    /// iOS closes an app that opens the camera without this text.
    @Test func cameraPermissionTextExists() throws {
        let text = try #require(Bundle.main.object(forInfoDictionaryKey: "NSCameraUsageDescription") as? String)
        #expect(!text.isEmpty)
    }
}
