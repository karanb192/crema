import XCTest
import CremaCore
@testable import Crema

final class TranscriptAttributionTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let project = "/dev/sample"
    private let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    override func tearDownWithError() throws {
        if FileManager.default.fileExists(atPath: root.path) {
            try FileManager.default.removeItem(at: root)
        }
    }

    func testChangingWorkingDirectoryDoesNotShareAnotherSessionsWrite() throws {
        try addTranscript(account: "a", pid: 101, active: false, withRecord: true)
        try addTranscript(account: "a", pid: 102, active: true, withRecord: true)
        XCTAssertEqual(scan(accounts: ["a", "a"], directories: [project, project + "/sub"]), [102])
    }

    func testSeparateAccountsCanUseTheirOwnFolderFallbackInOneCheckout() throws {
        try addTranscript(account: "a", pid: 101, active: true, withRecord: false)
        try addTranscript(account: "b", pid: 102, active: false, withRecord: false)
        XCTAssertEqual(scan(accounts: ["a", "b"], directories: [project, project]), [101])
    }

    func testTwoNamesForTheSameStoreDoNotMakeItsFallbackExclusive() throws {
        try addTranscript(account: "a", pid: 101, active: false, withRecord: true)
        try addTranscript(account: "a", pid: 102, active: true, withRecord: true)
        try FileManager.default.createSymbolicLink(at: root.appendingPathComponent("alias"),
                                                    withDestinationURL: root.appendingPathComponent("a"))
        XCTAssertEqual(scan(accounts: ["a", "alias"], directories: [project, project + "/sub"]), [102])
    }

    private func addTranscript(account: String, pid: pid_t, active: Bool, withRecord: Bool) throws {
        let config = root.appendingPathComponent(account)
        let projects = config.appendingPathComponent("projects/" + SessionActivityProbe.encodeProjectPath(project))
        let file = projects.appendingPathComponent("\(pid).jsonl")
        try FileManager.default.createDirectory(at: projects, withIntermediateDirectories: true)
        try Data().write(to: file)
        try FileManager.default.setAttributes([.modificationDate: active ? now : now.addingTimeInterval(-600)],
                                              ofItemAtPath: file.path)
        if withRecord {
            let sessions = config.appendingPathComponent("sessions")
            try FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
            let record = try JSONSerialization.data(withJSONObject: ["sessionId": String(pid), "cwd": project])
            try record.write(to: sessions.appendingPathComponent("\(pid).json"))
        }
    }

    private func scan(accounts: [String], directories: [String]) -> Set<pid_t> {
        let processes = accounts.indices.map { index in
            ScannedProcess(pid: pid_t(101 + index), ppid: 1, name: "claude", cpuNanos: 0,
                           startTime: now.addingTimeInterval(-900), cwd: "")
        }
        let rule = Rule(displayName: "Claude", pattern: "claude", kind: .whileAgentWorking)
        return SessionScanner().evaluate({ _ in processes }, rules: [rule], now: now, commandLineFor: { pid in
            let config = self.root.appendingPathComponent(accounts[Int(pid) - 101])
            return .init(arguments: ["claude"], configDir: config.path)
        }, cwdFor: { directories[Int($0) - 101] }).workingPIDs
    }
}
