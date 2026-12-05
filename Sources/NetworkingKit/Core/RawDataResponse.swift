//
//  RawDataResponse.swift
//  NetworkingKit
//
//  Copyright (c) 2026 NetworkingKit contributors.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import Foundation

/// A successful response delivered as the bytes the server sent, without decoding.
///
/// Use it as a request's `Response` for files such as audio, images, and documents.
/// Response interceptors still run before the bytes are returned, and an empty body is
/// returned as empty data instead of failing with `NetworkError.emptyResponse`.
public struct RawDataResponse: Decodable, Sendable, Equatable {
    /// The response body after response interceptors have run.
    public let data: Data

    /// Creates a response from bytes, for tests and custom transports.
    public init(data: Data) {
        self.data = data
    }

    /// Decodes bytes stored as a single value, so the type can also appear inside a decoded model.
    public init(from decoder: Decoder) throws {
        data = try decoder.singleValueContainer().decode(Data.self)
    }
}
