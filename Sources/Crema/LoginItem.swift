import ServiceManagement

protocol LoginItemService {
    var status: SMAppService.Status { get }
    func register() throws
    func unregister() throws
}

extension SMAppService: LoginItemService {}

struct LoginItem {
    private(set) var status: SMAppService.Status
    private(set) var errorMessage: String?

    mutating func refresh(from service: LoginItemService) {
        let current = service.status
        if status != current { errorMessage = nil }
        status = current
    }

    mutating func setEnabled(_ enabled: Bool, using service: LoginItemService) {
        refresh(from: service)
        errorMessage = nil
        do {
            switch (enabled, status) {
            case (true, .notRegistered), (true, .notFound): try service.register()
            case (false, .enabled), (false, .requiresApproval): try service.unregister()
            default: return
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        status = service.status
        if enabled, status == .notFound, errorMessage == nil {
            errorMessage = "macOS could not find Crema. Move it to Applications, reopen it and try again."
        }
    }
}
