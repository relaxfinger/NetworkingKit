# NetworkingKit

[简体中文](README.zh-Hans.md) · [Documentation](Docs/README.md)

NetworkingKit is a native Swift networking library for iOS, macOS, tvOS, and watchOS. It provides typed REST and GraphQL requests, Swift Concurrency, Combine, HTTP caching, authentication, retries, observability, and transport security without third-party dependencies.

## Highlights

- Typed REST and GraphQL requests with `async/await` and Combine.
- Raw file downloads and absolute URLs, such as signed links, through the same request pipeline.
- Client profiles for shared headers, authentication, timeouts, retries, and localized errors on one base URL.
- Interceptors for headers, signing, authentication, logging, response envelopes, and test behavior.
- HTTP caching with memory or disk storage, per-request policies, stale-while-revalidate, ETag/`304`, `Vary`, offline reads, and concurrent request coalescing.
- Token refresh coordination, request concurrency limits, and route-scoped circuit breakers.
- OSLog, OpenTelemetry bridge points, metrics, request IDs, and certificate/public-key pinning.

## Requirements

- iOS 17+
- macOS 14+
- tvOS 17+
- watchOS 10+
- Swift 6.1+

## Installation

In Xcode, choose **File > Add Package Dependencies** and enter:

```text
https://github.com/relaxfinger/NetworkingKit.git
```

Or add the package manifest dependency:

```swift
dependencies: [
    .package(url: "https://github.com/relaxfinger/NetworkingKit.git", from: "2.6.0")
]
```

Add `NetworkingKit` to the target that defines requests or calls APIs.

## Quick start

### 1. Create a client for one base URL

One client owns one base URL, its session, transport, codecs, and request profiles. Use profiles when request families on that base URL need different shared behavior.

```swift
import Foundation
import NetworkingKit

final class AccountAPIClient: SharedNetworkClient, @unchecked Sendable {
    static let shared = AccountAPIClient()

    let baseURL = URL(string: "https://api.example.com")!
    let session: URLSession
    let defaultProfile = NetworkClientProfile(
        interceptors: [RequestIDInterceptor()],
        configuration: NetworkConfiguration(
            timeoutInterval: 15,
            retryPolicy: RetryPolicy(maxAttempts: 3)
        )
    )

    private init() {
        session = URLSession(configuration: .default)
    }

    func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }
}
```

### 2. Bind requests to that client

The App-level protocol gives every request for this base URL the same concrete client. Shared behavior belongs in client-owned profiles; endpoint paths, bodies, and query items remain on requests.

```swift
protocol AccountRequest: NetworkRequest where Client == AccountAPIClient {}

extension AccountRequest {
    var client: AccountAPIClient { .shared }
}
```

### 3. Define and execute a REST request

```swift
struct User: Decodable, Sendable {
    let id: String
    let name: String
}

struct GetUserRequest: AccountRequest, RestfulRequest {
    typealias Response = User

    var path: String { "/v1/users/123" }
    var method: HTTPMethod { .get }
    var queryItems: [URLQueryItem]? { nil }
    var body: (any Encodable & Sendable)? { nil }
    var contentType: String? { nil }
}

let user = try await GetUserRequest().execute()
```

`GraphQLRequest` provides `/graphql`, `POST`, and JSON headers by default:

```swift
struct UserProfile: Decodable, Sendable {
    let id: String
    let email: String
}

struct FetchProfileRequest: AccountRequest, GraphQLRequest {
    typealias Response = GraphQLResponse<UserProfile>
    var query: String { "query { user { id email } }" }
}

let response = try await FetchProfileRequest().execute()
let profile = response.data
let errors = response.errors
```

For a Combine screen, call `executePublisher()` on the same request.

## Backend API HTML reference

NetworkingKit can scan the App's Swift source and generate searchable HTML documentation. It contains one page per backend server, a configuration table, Feature-grouped endpoint tables, parameters, request types, and source files.

- **`BackendReferenceCommandPlugin` (recommended):** run **File → Packages → Generate Backend API Reference** in Xcode. It writes a shareable, commit-ready entry page to `Docs/BackendAPIReference/index.html` at the App project root.
- **`BackendReferencePlugin`:** add it under the App target's **Build Phases → Run Build Tool Plug-ins**. It refreshes the same reference on every build, but SwiftPM writes it only to Xcode Derived Data.

Use the Command Plugin when the HTML should remain in the project; use the Build Tool Plugin for an automatic, build-only preview. See [Backend API reference](Docs/BackendReferencePlugin.md) for setup, permissions, output locations, recognition rules, and troubleshooting.

## Documentation

The README is intentionally the shortest path to a first request. Use the detailed, bilingual documentation when building a production client:

| Topic | English | 简体中文 |
| --- | --- | --- |
| Documentation index | [Docs](Docs/README.md) | [文档索引](Docs/README.zh-Hans.md) |
| Client, requests, REST, GraphQL, file downloads, and Combine | [Getting started](Docs/GettingStarted.md) | [快速入门](Docs/GettingStarted.zh-Hans.md) |
| Multiple request behaviors on one base URL | [Client profiles](Docs/ClientProfiles.md) | [Client Profile](Docs/ClientProfiles.zh-Hans.md) |
| Memory/disk cache, HTTP semantics, offline mode | [Caching](Docs/Caching.md) | [缓存](Docs/Caching.zh-Hans.md) |
| Shared request/response processing | [Interceptors](Docs/Interceptors.md) | [拦截器](Docs/Interceptors.zh-Hans.md) |
| Bearer tokens and refresh coordination | [Authentication](Docs/Authentication.md) | [认证](Docs/Authentication.zh-Hans.md) |
| Retry, concurrency limits, circuit breakers | [Reliability](Docs/Reliability.md) | [稳定性](Docs/Reliability.zh-Hans.md) |
| Logs, tracing, and metrics | [Observability](Docs/Observability.md) | [可观测性](Docs/Observability.zh-Hans.md) |
| Stable errors and localized UI messages | [Errors](Docs/Errors.md) | [错误与本地化](Docs/Errors.zh-Hans.md) |
| Certificate and public-key pinning | [Security](Docs/Security.md) | [传输安全](Docs/Security.zh-Hans.md) |
| Backend API HTML reference and Xcode plugins | [Backend API reference](Docs/BackendReferencePlugin.md) | [后端 API HTML 文档](Docs/BackendReferencePlugin.zh-Hans.md) |

## Demo

[`Examples/NetworkingKitDemo`](Examples/NetworkingKitDemo) is a SwiftUI iOS and macOS app that demonstrates three request profiles on one client, REST, GraphQL, a raw image download from an absolute URL, interceptors, token refresh wiring, disk caching with a per-request refresh, concurrent request coalescing, a route circuit breaker, concurrency limiting, and localized errors.

## Development

Run the package tests with:

```bash
swift test
```

The public API compatibility fixture is compiled in CI to catch source-breaking changes from a third-party integration perspective.

## Contributing and security

Read [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request. Report security vulnerabilities privately using the contact method in [SECURITY.md](SECURITY.md).

## License

NetworkingKit is released under the [MIT License](LICENSE).
