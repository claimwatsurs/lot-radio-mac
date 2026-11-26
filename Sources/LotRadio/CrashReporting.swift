import Foundation
import LotRadioCore

enum CrashReporting {
    private static var logger: (any EventLogging)?

    static func install(_ logger: any EventLogging) {
        self.logger = logger
        NSSetUncaughtExceptionHandler { exception in
            let stack = exception.callStackSymbols.joined(separator: "\n")
            CrashReporting.logger?.crash(
                "uncaughtException",
                message: "\(exception.name.rawValue): \(exception.reason ?? "")",
                stack: stack
            )
        }
    }
}
