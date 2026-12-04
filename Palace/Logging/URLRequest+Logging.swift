//
//  URLRequest+NYPL.swift
//  The Palace Project
//
//  Created by Ettore Pasquini on 4/8/20.
//  Copyright © 2020 NYPL Labs. All rights reserved.
//

import Foundation

// Query parameters that must never appear in logs in clear text.
// Keep this list conservative: new authentication-related parameters should be added here.
private let sensitiveURLQueryParameterNames = [
  "access_token",
  "auth",
  "authorization",
  "assertion",
  "barcode",
  "client_secret",
  "code",
  "device_token",
  "fcm_token",
  "credential",
  "id_token",
  "password",
  "pin",
  "refresh_token",
  "secret",
  "token"
]

extension URL {
  /// Returns a URL suitable for diagnostics by redacting sensitive query values.
  /// The original URL is not modified; only the string representation is sanitized.
  var loggableString: String {
    guard var components = URLComponents(url: self, resolvingAgainstBaseURL: false) else {
      return absoluteString
    }

    components.queryItems = components.queryItems?.map { queryItem in
      if sensitiveURLQueryParameterNames.contains(queryItem.name.lowercased()) {
        return URLQueryItem(name: queryItem.name, value: "[REDACTED]")
      }
      return queryItem
    }

    return components.url?.absoluteString ?? absoluteString
  }
}

extension URLRequest {

  /// Since a request can include sensitive data such as access tokens, etc,
  /// this computed variable includes a "safe" set of data that we can log.
  var loggableString: String {
    let methodAndURL = "\(httpMethod ?? "") \(url?.loggableString ?? "")"
    // Authorization headers may contain bearer tokens, so they are excluded entirely.
    let headers = allHTTPHeaderFields?.filter {
      $0.key.lowercased() != "authorization"
    } ?? [:]

    return "\(methodAndURL)\n  headers: \(headers)"
  }

}

@objc extension NSURLRequest {
  var loggableString: String {
    return (self as URLRequest).loggableString
  }
}

extension URLRequest {
  var isTokenAuthorized: Bool {
    self.allHTTPHeaderFields?["Authorization"]?.hasPrefix("Bearer") ?? false
  }
}
