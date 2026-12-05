//
//  NetworkRequest.swift
//  NetworkingKit
//
//  Copyright (c) 2026 NetworkingKit contributors.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
@preconcurrency import Combine

/// The base protocol for all network requests.
///
/// `Client` keeps a request bound to its owning base URL at compile time,
/// while `Response` describes the model decoded from a successful response.
public protocol NetworkRequest<Client, Response>: Sendable {
    associatedtype Client: NetworkClient
    associatedtype Response: Decodable & Sendable
    
    /// The client supplied by an app-specific base type or concrete request.
    var client: Client { get }

    /// The client-owned behavior profile used to execute this request.
    var clientProfile: NetworkClientProfile { get }
    
    /// The request path relative to the client's base URL.
    var path: String { get }
    
    /// The HTTP method to use for the request.
    var method: HTTPMethod { get }
    
    /// Additional HTTP headers for the request.
    var headers: [String: String]? { get }
    
    /// The request timeout in seconds. Defaults to the client's configured timeout.
    var timeoutInterval: TimeInterval { get }

    /// Overrides the cache behavior for this request when the client's transport
    /// supports request-level cache policies. `nil` uses the transport default.
    var cachePolicy: NetworkCachePolicy? { get }

    /// A complete URL that replaces `client.baseURL` and `path`, such as a signed download
    /// link returned by the service. `nil`, the default, resolves `path` against the base URL.
    ///
    /// The selected profile's interceptors still run. When the URL's host is not the client's
    /// own, select a profile that does not attach credentials.
    var absoluteURL: URL? { get }
    
    // MARK: - Execution
    func execute() async throws -> Response
    func executePublisher() -> AnyPublisher<Response, NetworkError>
}
