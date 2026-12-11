//
//  DemoViewModel.swift
//  NetworkingKitDemo
//
//  Copyright (c) 2026 NetworkingKit contributors.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation
import NetworkingKit

@MainActor
final class DemoViewModel: ObservableObject {
    @Published private(set) var restCharacter: RESTCharacter?
    @Published private(set) var avatarData: Data?
    @Published private(set) var avatarMessage: String?
    @Published private(set) var graphQLCharacter: GraphQLCharacterPayload.Character?
    @Published private(set) var message = "Choose a request to begin"
    @Published private(set) var isLoading = false

    var localizedErrorExample: String {
        let error = NetworkError.unauthorized(headers: [:], body: Data())
        return error.localizedDescription(using: AppNetworkClient.shared.defaultProfile.configuration.errorLocalizer)
    }

    /// Loads the character, then its avatar. Pass `.networkOnly` to bypass the cached character.
    func loadRESTCharacter(cachePolicy: NetworkCachePolicy? = nil) {
        Task {
            beginLoading()
            do {
                let character = try await GetCharacterRequest(id: DemoConstants.characterID, cachePolicy: cachePolicy).execute()
                restCharacter = character
                graphQLCharacter = nil
                await loadAvatar(from: character.image)
            } catch { message = localizedMessage(for: error) }
            isLoading = false
        }
    }

    func loadGraphQLCharacter() {
        Task {
            beginLoading()
            do {
                let response = try await FetchCharacterProfileRequest(id: DemoConstants.characterID).execute()
                graphQLCharacter = response.data?.character
                restCharacter = nil
                if let error = response.errors?.first { message = error.message }
            } catch { message = localizedMessage(for: error) }
            isLoading = false
        }
    }

    private func loadAvatar(from link: URL) async {
        avatarMessage = nil
        do { avatarData = try await DownloadAvatarRequest(link: link).execute().data }
        catch {
            avatarData = nil
            avatarMessage = localizedMessage(for: error)
        }
    }

    private func beginLoading() { message = "Loading…"; isLoading = true }

    private func localizedMessage(for error: Error) -> String {
        guard let networkError = error as? NetworkError else { return error.localizedDescription }
        return networkError.localizedDescription(using: AppNetworkClient.shared.defaultProfile.configuration.errorLocalizer)
    }
}

private enum DemoConstants {
    static let characterID = "1"
    static let retryAttempts = 2
    static let requestTimeout: TimeInterval = 15
}

/// Defines the HTTP cache behavior used by the Demo client.
///
/// A disk cache makes successful GET responses available after the app relaunches.
/// The server can override the fallback TTL with `Cache-Control` or `Expires`.
private enum DemoCacheConfiguration {
    static let maximumDiskSize = 20 * 1_024 * 1_024
    static let fallbackTTL: TimeInterval = 5 * 60

    static var directory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("NetworkingKitDemoHTTPResponses", isDirectory: true)
    }
}

/// Demonstrates the actor-backed token store required by refreshing authentication.
///
/// This public API does not require credentials, so the demo returns `nil` values.
private actor DemoTokenProvider: AccessTokenProviding {
    static let shared = DemoTokenProvider()

    func accessToken() async -> String? { nil }

    func refreshAccessToken() async throws -> String? { nil }
}

// MARK: - App networking layer

private enum AppNetworkConfiguration {
    static let `default` = NetworkConfiguration(
        timeoutInterval: DemoConstants.requestTimeout,
        retryPolicy: RetryPolicy(maxAttempts: DemoConstants.retryAttempts),
        errorLocalizer: AppNetworkErrorLocalizer()
    )
}

final class AppNetworkClient: SharedNetworkClient, @unchecked Sendable {
    static let shared = AppNetworkClient()

    let baseURL = URL(string: "https://rickandmortyapi.com")!
    let session: URLSession
    let transport: any NetworkTransport
    private let refreshingAuthentication = RefreshingAuthInterceptor(provider: DemoTokenProvider.shared)
    private let responseCache = DiskResponseCache(
        directory: DemoCacheConfiguration.directory,
        maximumSize: DemoCacheConfiguration.maximumDiskSize
    )
    private let circuitBreakers = CircuitBreakerRegistry(failureThreshold: 3, resetTimeout: 20)
    private let networkMetrics = NetworkMetrics()

    var defaultProfile: NetworkClientProfile {
        profile(api: "REST")
    }

    var graphQLProfile: NetworkClientProfile {
        profile(api: "GraphQL")
    }

    /// Omits authentication, because an absolute URL can point at another host.
    let downloadProfile = NetworkClientProfile(
        interceptors: [RequestIDInterceptor()],
        configuration: AppNetworkConfiguration.default
    )

    var observers: [any NetworkObserving] {
        [DemoNetworkObserver(), NetworkMetricsObserver(metrics: networkMetrics)]
    }
    let executionController: (any NetworkExecutionControlling)? = RequestConcurrencyLimiter(maximumConcurrentRequests: 4)

    private init() {
        let configuration = URLSessionConfiguration.default
        let session = URLSession(configuration: configuration)
        self.session = session
        // Build the transport once: request coalescing keeps its in-flight state per instance.
        self.transport = CachingTransport(
            upstream: RequestCoalescingTransport(
                upstream: RouteCircuitBreakingTransport(
                    upstream: URLSessionTransport(session: session),
                    registry: circuitBreakers
                )
            ),
            cache: responseCache,
            policy: .returnCacheElseLoad,
            defaultTTL: DemoCacheConfiguration.fallbackTTL
        )
    }

    func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }

    private func profile(api: String) -> NetworkClientProfile {
        NetworkClientProfile(
            interceptors: [
                RequestIDInterceptor(),
                DemoCommonHeadersInterceptor(api: api),
                refreshingAuthentication,
                LoggingInterceptor(logBodies: false) { print($0) }
            ],
            authentication: refreshingAuthentication,
            configuration: AppNetworkConfiguration.default
        )
    }
}

/// Sends request lifecycle events to the Demo console without affecting request execution.
actor DemoNetworkObserver: NetworkObserving {
    func record(_ event: NetworkEvent) async {
        switch event {
        case let .started(context):
            print("📡 [\(context.id)] \(context.method.rawValue) \(context.url.absoluteString)")
        case let .finished(context, outcome):
            let status = outcome.statusCode.map(String.init) ?? "transport"
            print("📊 [\(context.id)] \(status) in \(String(format: "%.3f", outcome.duration))s")
        }
    }
}

/// Demonstrates app-wide request headers configured once on the network client.
struct DemoCommonHeadersInterceptor: NetworkInterceptor {
    let api: String

    func adapt(_ request: URLRequest) async throws -> URLRequest {
        var request = request
        request.setValue("NetworkingKitDemo", forHTTPHeaderField: "X-Demo-Client")
        request.setValue("iOS/macOS", forHTTPHeaderField: "X-Client-Platform")
        request.setValue(api, forHTTPHeaderField: "X-Demo-API")
        return request
    }
}

struct AppNetworkErrorLocalizer: NetworkErrorLocalizing {
    func message(for error: NetworkError, locale: Locale) -> String {
        switch error {
        case .invalidURL:
            return localized("network.error.invalid_url", locale: locale)
        case .invalidRequest:
            return localized("network.error.invalid_request", locale: locale)
        case .nonHTTPResponse:
            return localized("network.error.non_http_response", locale: locale)
        case let .http(statusCode, _, _):
            return String(format: localized("network.error.http_status", locale: locale), statusCode)
        case .unauthorized:
            return localized("network.error.unauthorized", locale: locale)
        case let .authenticationRefreshFailed(message):
            return String(format: localized("network.error.interceptor_failed", locale: locale), message)
        case .emptyResponse:
            return localized("network.error.empty_response", locale: locale)
        case let .decodingFailed(message):
            return String(format: localized("network.error.decoding_failed", locale: locale), message)
        case let .encodingFailed(message):
            return String(format: localized("network.error.encoding_failed", locale: locale), message)
        case let .interceptorFailed(message):
            return String(format: localized("network.error.interceptor_failed", locale: locale), message)
        case let .transport(message):
            return String(format: localized("network.error.transport_failed", locale: locale), message)
        case .cancelled:
            return localized("network.error.cancelled", locale: locale)
        }
    }

    private func localized(_ key: String, locale: Locale) -> String {
        String(localized: String.LocalizationValue(key), bundle: .main, locale: locale)
    }
}

/// The request contract for endpoints served by `AppNetworkClient`.
protocol AppNetworkRequest: NetworkRequest where Client == AppNetworkClient {}

extension AppNetworkRequest {
    var client: AppNetworkClient { .shared }
}

// MARK: - REST

struct RESTCharacter: Codable, Sendable {
    let id: Int
    let name: String
    let species: String
    let status: String
    let image: URL
}

struct GetCharacterRequest: AppNetworkRequest, RestfulRequest {
    typealias Response = RESTCharacter
    private let id: String
    let cachePolicy: NetworkCachePolicy?

    init(id: String, cachePolicy: NetworkCachePolicy? = nil) {
        self.id = id
        self.cachePolicy = cachePolicy
    }
    var path: String { "/api/character/\(id)" }
    var method: HTTPMethod { .get }
    var queryItems: [URLQueryItem]? { nil }
    var body: (any Encodable & Sendable)? { nil }
    var contentType: String? { nil }
}

// MARK: - Downloads

/// Downloads the raw bytes of a complete link returned by the service.
struct DownloadAvatarRequest: AppNetworkRequest, RestfulRequest {
    typealias Response = RawDataResponse
    let link: URL

    var clientProfile: NetworkClientProfile { client.downloadProfile }
    var absoluteURL: URL? { link }
    /// Ignored at run time because `absoluteURL` is set; labels the generated API reference.
    var path: String { "/api/character/avatar" }
    var method: HTTPMethod { .get }
    var queryItems: [URLQueryItem]? { nil }
    var body: (any Encodable & Sendable)? { nil }
    var contentType: String? { nil }
}

// MARK: - GraphQL

struct GraphQLCharacterPayload: Codable, Sendable {
    struct Character: Codable, Sendable { let name: String; let species: String; let status: String }
    let character: Character?
}

struct FetchCharacterProfileRequest: AppNetworkRequest, GraphQLRequest {
    typealias Response = GraphQLResponse<GraphQLCharacterPayload>
    private let id: String

    init(id: String) { self.id = id }
    var clientProfile: NetworkClientProfile { client.graphQLProfile }
    var query: String {
        """
        query Character($id: ID!) {
          character(id: $id) {
            name
            species
            status
          }
        }
        """
    }
    var variables: [String: AnyEncodable]? {
        ["id": AnyEncodable(id)]
    }
}
