import os
import Foundation
import FirebaseCrashlytics

final class Log: NSObject {
  static var dateFormatter: DateFormatter = {
    let formatter = DateFormatter()
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    return formatter
  }()

  // Log levels should reflect the significance of the event:
  // - DEBUG: Detailed development diagnostics. Visible only in development builds.
  // - INFO: Normal application flow and notable state changes.
  // - WARNING: Recoverable or unexpected situations that do not stop the operation.
  // - ERROR: An operation failed or an error requires investigation.
  // - FAULT: Severe system-level failures that may affect the application broadly.
  //
  // In non-debug device builds, INFO, WARNING, ERROR, and FAULT are also kept as
  // Crashlytics breadcrumbs, while DEBUG remains development-only.
  private class func levelToString(_ level: OSLogType) -> String {
    switch level {
    case .debug:
      return "DEBUG"
    case .info:
      return "INFO"
    case .error:
      return "ERROR"
    case .fault:
      return "FAULT"
    default:
      return "WARNING"
    }
  }

  /// Writes a log event to the system log and, when applicable, to Crashlytics.
  ///
  /// The source information is prepared using the provided tag, line, and
  /// function. The same source information is used for both destinations.
  ///
  /// In DEBUG builds, all log levels are passed to `os_log`.
  /// In non-DEBUG builds, `.debug` messages are omitted from the system log.
  /// On a device, non-DEBUG builds also send non-debug messages to Crashlytics
  /// as log entries that can provide context for crash reports.
  ///
  /// - Parameters:
  ///   - level: The severity of the event.
  ///   - tag: A source or category identifier for the event.
  ///   - message: A human-readable description of what happened.
  ///   - line: An optional source line number passed to `sourceLocation`.
  ///   - function: An optional source function or method name.
  private class func log(
    _ level: OSLogType,
    _ tag: String,
    _ message: String,
    line: Int? = nil,
    function: String? = nil
  ) {

    // Use the same source information for the system log and Crashlytics.
    let source = sourceLocation(tag: tag, line: line, function: function)

    // Send non-debug messages to Crashlytics only in non-DEBUG device builds.
    #if !targetEnvironment(simulator) && !DEBUG
    if level != .debug {
      let timestamp = dateFormatter.string(from: Date())
      let eventMessage = formattedMessage(source: source, message: message)
      let crashlyticsMessage = "[\(levelToString(level))] \(timestamp) \(eventMessage)"

      Crashlytics.crashlytics().log(crashlyticsMessage)
    }
    #endif

    let systemLogMessage = formattedMessage(source: source, message: message)

    #if DEBUG
    // Pass all log levels to the system log in DEBUG builds.
    os_log("%{public}@", type: level, systemLogMessage)
    #else
    // Keep debug messages out of the system log in non-DEBUG builds.
    if level != .debug {
      os_log("%{public}@", type: level, systemLogMessage)
    }
    #endif
  }

  private class func formattedMessage(source: String, message: String) -> String {
    source.isEmpty ? message : "\(source) - \(message)"
  }

  private class func sourceLocation(tag: String, line: Int?, function: String?) -> String {
    let file = trimTag(tag)
    guard !file.isEmpty else { return "" }

    var location = file
    if let line {
      location += ":\(line)"
    }
    if let function, !function.isEmpty {
      location += ":\(function)"
    }
    return location
  }

  /** For objc compatibility only. */
  @objc class func log(_ message: String) {
    log(.default, "", message)
  }

  class func debug(
    _ tag: String,
    _ message: String,
    line: Int = #line,
    function: String = #function
  ) {
    log(.debug, tag, message, line: line, function: function)
  }

  // Objective-C-compatible entry points used by the TPPLOG macros.
  @objc(debugMessage:file:line:function:)
  class func debugMessage(
    _ message: String,
    file: String,
    line: Int,
    function: String
  ) {
    debug(file, message, line: line, function: function)
  }

  @objc(warnMessage:file:line:function:)
  class func warnMessage(
    _ message: String,
    file: String,
    line: Int,
    function: String
  ) {
    warn(file, message, line: line, function: function)
  }

  @objc(errorMessage:file:line:function:)
  class func errorMessage(
    _ message: String,
    file: String,
    line: Int,
    function: String
  ) {
    error(file, message, line: line, function: function)
  }
  
  class func info(
    _ tag: String,
    _ message: String,
    line: Int = #line,
    function: String = #function
  ) {
    log(.info, tag, message, line: line, function: function)
  }
  
  class func warn(
    _ tag: String,
    _ message: String,
    line: Int = #line,
    function: String = #function
  ) {
    log(.default, tag, message, line: line, function: function)
  }

  class func error(
    _ tag: String,
    _ message: String,
    line: Int = #line,
    function: String = #function
  ) {
    log(.error, tag, message, line: line, function: function)
  }

  /**
   Fault-level messages are intended for capturing system-level or
   multi-process errors only.
   */
  class func fault(_ tag: String, _ message: String) {
    log(.fault, tag, message)
  }

  // Avoid including source paths related to the build machine/user such as
  // "/Users/<username>/<local-path>/.../Simplified"
  private class func trimTag(_ tag: String) -> String {
    guard tag.starts(with: "/") else {
      return tag
    }

    // Keep only the source file name. This works regardless of the repository's
    // local folder name or the path used by the build machine.
    return tag.split(separator: "/").last.map(String.init) ?? tag
  }
}
