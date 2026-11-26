import Foundation

public struct LogEvent: Equatable, Sendable {
    public var timestamp: Date
    public var kind: Kind
    public var name: String
    public var metadata: [String: String]
    public var message: String?
    public var stack: String?

    public enum Kind: String, Equatable, Sendable {
        case event
        case error
        case crash
    }

    public init(timestamp: Date = Date(), kind: Kind, name: String, metadata: [String: String] = [:], message: String? = nil, stack: String? = nil) {
        self.timestamp = timestamp
        self.kind = kind
        self.name = name
        self.metadata = metadata
        self.message = message
        self.stack = stack
    }
}

public protocol EventLogging: AnyObject, Sendable {
    func log(_ event: LogEvent)
}

public extension EventLogging {
    func event(_ name: String, metadata: [String: String] = [:]) {
        log(LogEvent(kind: .event, name: name, metadata: metadata))
    }

    func error(_ name: String, message: String, metadata: [String: String] = [:], stack: String? = Thread.callStackSymbols.joined(separator: "\n")) {
        log(LogEvent(kind: .error, name: name, metadata: metadata, message: message, stack: stack))
    }

    func crash(_ name: String, message: String, stack: String?) {
        log(LogEvent(kind: .crash, name: name, message: message, stack: stack))
    }
}

/// Writes events and errors to local files only. Nothing is sent off the machine.
public final class FileEventLogger: EventLogging, @unchecked Sendable {
    public let directory: URL
    private let queue = DispatchQueue(label: "com.carlosramirez.LotRadio.logger")
    private let iso: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()

    public init(directory: URL) {
        self.directory = directory
    }

    public static func defaultDirectory() -> URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Logs", isDirectory: true)
            .appendingPathComponent(LotRadioDefaults.logDirectoryName, isDirectory: true)
    }

    public func log(_ event: LogEvent) {
        queue.sync {
            do {
                try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                let url = fileURL(for: event)
                let line = format(event) + "\n"
                if FileManager.default.fileExists(atPath: url.path) {
                    let handle = try FileHandle(forWritingTo: url)
                    defer { try? handle.close() }
                    try handle.seekToEnd()
                    if let data = line.data(using: .utf8) {
                        try handle.write(contentsOf: data)
                    }
                } else {
                    try line.write(to: url, atomically: true, encoding: .utf8)
                }
            } catch {
                fputs("LotRadio logger failed: \(error)\n", stderr)
            }
        }
    }

    private func fileURL(for event: LogEvent) -> URL {
        let day = dayStamp(event.timestamp)
        switch event.kind {
        case .event:
            return directory.appendingPathComponent("events-\(day).log")
        case .error:
            return directory.appendingPathComponent("errors-\(day).log")
        case .crash:
            return directory.appendingPathComponent("crash-\(day).log")
        }
    }

    private func format(_ event: LogEvent) -> String {
        var parts = [
            iso.string(from: event.timestamp),
            event.kind.rawValue.uppercased(),
            event.name,
        ]
        if !event.metadata.isEmpty {
            let meta = event.metadata.keys.sorted().map { "\($0)=\(event.metadata[$0] ?? "")" }.joined(separator: " ")
            parts.append(meta)
        }
        if let message = event.message, !message.isEmpty {
            parts.append(message.replacingOccurrences(of: "\n", with: " | "))
        }
        var line = parts.joined(separator: "\t")
        if let stack = event.stack, !stack.isEmpty {
            line += "\n" + stack
        }
        return line
    }

    private func dayStamp(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone.current
        f.dateFormat = "yyyy-MM-dd"
        return f.string(from: date)
    }
}

/// In-memory logger for tests.
public final class MemoryEventLogger: EventLogging, @unchecked Sendable {
    public private(set) var events: [LogEvent] = []
    private let lock = NSLock()

    public init() {}

    public func log(_ event: LogEvent) {
        lock.lock()
        events.append(event)
        lock.unlock()
    }
}
