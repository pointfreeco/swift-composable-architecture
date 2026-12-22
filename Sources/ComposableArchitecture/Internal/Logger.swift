import Combine
import OSLog

@_spi(Logging)
#if ReliableConcurrency && compiler(>=6.2)
  @MainActor
#else
  @preconcurrency @MainActor
#endif
public final class Logger {
  public static let shared = Logger()
  public var isEnabled = false
  @Published public var logs: [String] = []
  #if DEBUG
    var logger: os.Logger {
      os.Logger(subsystem: "composable-architecture", category: "store-events")
    }
    public func log(level: OSLogType = .default, _ string: @autoclosure () -> String) {
      guard self.isEnabled else { return }
      let string = string()
      if isRunningForPreviews {
        print("\(string)")
      } else {
        self.logger.log(level: level, "\(string)")
      }
      self.logs.append(string)
    }
    public func clear() {
      self.logs = []
    }
  #else
    @inlinable @inline(__always)
    public func log(level: OSLogType = .default, _ string: @autoclosure () -> String) {
    }
    @inlinable @inline(__always)
    public func clear() {
    }
  #endif
}

private let isRunningForPreviews =
  ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"
