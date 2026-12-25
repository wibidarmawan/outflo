//
//  FileSafetyCopyStoreTests.swift
//  DataTests
//
//  Created by Wibi Darmawan on 25/12/26.
//

import Domain
import Foundation
import Testing
@testable import Data

@Suite struct FileSafetyCopyStoreTests {
    private static let oldContents = Data("old copy".utf8)
    private static let newContents = Data("new copy".utf8)

    /// Not created yet, as on a phone that never restored.
    private let directory = URL.temporaryDirectory.appending(path: "FileSafetyCopyStoreTests-\(UUID().uuidString)")

    private var store: FileSafetyCopyStore { FileSafetyCopyStore(directory: directory) }

    private func removeDirectory() {
        try? FileManager.default.removeItem(at: directory)
    }

    /// A store whose current copy holds `oldContents`.
    private func makeStoreWithCurrentCopy() throws -> FileSafetyCopyStore {
        let store = store
        try store.stage(Self.oldContents)
        try store.promoteStaged()
        return store
    }

    private func setModificationDate(_ date: Date, of fileName: String) throws {
        try FileManager.default.setAttributes(
            [.modificationDate: date],
            ofItemAtPath: directory.appending(path: fileName).path(percentEncoded: false)
        )
    }

    @Test func holdsNothingAtFirst() throws {
        #expect(try store.current() == nil)
        #expect(try store.staged() == nil)
        #expect(store.savedAt() == nil)
    }

    @Test func stagingKeepsTheCurrentCopy() throws {
        defer { removeDirectory() }
        let store = try makeStoreWithCurrentCopy()

        try store.stage(Self.newContents)

        #expect(try store.current() == Self.oldContents)
        #expect(try store.staged() == Self.newContents)
    }

    @Test func promotingReplacesIt() throws {
        defer { removeDirectory() }
        let store = try makeStoreWithCurrentCopy()
        try store.stage(Self.newContents)
        let oldDate = Date(timeIntervalSince1970: 1_600_000_000)
        let stagedDate = Date(timeIntervalSince1970: 1_700_000_000)
        try setModificationDate(oldDate, of: "previous.json")
        try setModificationDate(stagedDate, of: "staged.json")
        #expect(store.savedAt() == oldDate)

        try store.promoteStaged()

        #expect(try store.current() == Self.newContents)
        #expect(try store.staged() == nil)
        #expect(store.savedAt() == stagedDate)
    }

    @Test func promotingWithNothingStagedThrowsAndKeepsTheCurrentCopy() throws {
        defer { removeDirectory() }
        let store = try makeStoreWithCurrentCopy()

        #expect(throws: (any Error).self) {
            try store.promoteStaged()
        }

        #expect(try store.current() == Self.oldContents)
    }

    @Test func discardingRemovesOnlyTheStagedOne() throws {
        defer { removeDirectory() }
        let store = try makeStoreWithCurrentCopy()
        try store.stage(Self.newContents)

        try store.discardStaged()

        #expect(try store.staged() == nil)
        #expect(try store.current() == Self.oldContents)
    }

    @Test func discardingWithNothingStagedSucceeds() throws {
        defer { removeDirectory() }

        #expect(throws: Never.self) {
            try store.discardStaged()
        }
    }

    @Test func survivesANewInstance() throws {
        defer { removeDirectory() }
        _ = try makeStoreWithCurrentCopy()
        try store.stage(Self.newContents)

        #expect(try store.current() == Self.oldContents)
        #expect(try store.staged() == Self.newContents)
    }

    @Test func aCopyThatCannotBeReadThrows() throws {
        defer { removeDirectory() }
        // A folder where each file should be: present, but not readable as one.
        for fileName in ["previous.json", "staged.json"] {
            try FileManager.default.createDirectory(at: directory.appending(path: fileName), withIntermediateDirectories: true)
        }

        #expect(throws: (any Error).self) {
            try store.current()
        }
        #expect(throws: (any Error).self) {
            try store.staged()
        }
    }
}
