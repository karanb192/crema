import ServiceManagement
import XCTest
@testable import Crema

final class LoginItemTests: XCTestCase {
    private final class Service: LoginItemService {
        var status: SMAppService.Status = .notRegistered
        var registeredStatus: SMAppService.Status = .enabled
        var error: Error?
        var registerCalls = 0
        var unregisterCalls = 0

        func register() throws {
            registerCalls += 1
            if let error { throw error }
            status = registeredStatus
        }

        func unregister() throws {
            unregisterCalls += 1
            if let error { throw error }
            status = .notRegistered
        }
    }

    func testPendingApprovalCanBeCancelledWithoutRegisteringAgain() {
        let service = Service()
        service.registeredStatus = .requiresApproval
        var item = LoginItem(status: .notRegistered)
        item.setEnabled(true, using: service)
        XCTAssertEqual(item.status, .requiresApproval)
        item.setEnabled(true, using: service)
        XCTAssertEqual(service.registerCalls, 1)
        item.setEnabled(false, using: service)
        XCTAssertEqual(service.unregisterCalls, 1)
        XCTAssertEqual(item.status, .notRegistered)
    }

    func testReadsSystemSettingsBeforeActingAndOnReturn() {
        let service = Service()
        var item = LoginItem(status: .notRegistered)
        service.status = .requiresApproval
        item.setEnabled(true, using: service)
        XCTAssertEqual(service.registerCalls, 0)
        XCTAssertEqual(item.status, .requiresApproval)
        service.status = .enabled
        item.refresh(from: service)
        XCTAssertEqual(item.status, .enabled)
        item.setEnabled(false, using: service)
        XCTAssertEqual(item.status, .notRegistered)
    }

    func testFreshInstallCanRegisterWhenSystemInitiallyReturnsNotFound() {
        let service = Service()
        service.status = .notFound
        service.registeredStatus = .notFound
        var item = LoginItem(status: .notFound)
        item.setEnabled(true, using: service)
        XCTAssertEqual(service.registerCalls, 1)
        XCTAssertNotNil(item.errorMessage)
        service.registeredStatus = .requiresApproval
        item.setEnabled(true, using: service)
        XCTAssertEqual(item.status, .requiresApproval)
        XCTAssertNil(item.errorMessage)
    }

    func testFailuresKeepSystemStatusAndProvideVisibleFeedbackUntilRecovery() {
        let service = Service()
        var item = LoginItem(status: .notRegistered)
        service.error = NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "Try again"])
        item.setEnabled(true, using: service)
        XCTAssertEqual(item.errorMessage, "Try again")
        XCTAssertEqual(item.status, .notRegistered)
        service.error = nil
        item.setEnabled(true, using: service)
        XCTAssertEqual(item.status, .enabled)
        XCTAssertNil(item.errorMessage)
        service.error = NSError(domain: "test", code: 2)
        item.setEnabled(false, using: service)
        XCTAssertEqual(item.status, .enabled)
        XCTAssertNotNil(item.errorMessage)
    }
}
