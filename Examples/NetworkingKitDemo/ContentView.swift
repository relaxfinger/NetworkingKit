//
//  ContentView.swift
//  NetworkingKitDemo
//
//  Copyright (c) 2026 NetworkingKit contributors.
//  Licensed under the MIT License. See LICENSE in the project root for license information.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var model = DemoViewModel()

    var body: some View {
        NavigationView {
            VStack(spacing: DemoLayout.verticalSpacing) {
                Image(systemName: "network")
                    .font(.system(size: DemoLayout.iconSize))
                    .foregroundStyle(.tint)

                Group {
                    if let character = model.restCharacter {
                        VStack(spacing: DemoLayout.resultSpacing) {
                            avatar
                            Text("REST Character #\(character.id)").font(.headline)
                            Text(character.name).font(.title3.bold())
                            Text("\(character.species) · \(character.status)").foregroundStyle(.secondary)
                        }
                    } else if let character = model.graphQLCharacter {
                        VStack(spacing: DemoLayout.resultSpacing) {
                            Text("GraphQL Character").font(.headline)
                            Text(character.name).font(.title3.bold())
                            Text("\(character.species) · \(character.status)").foregroundStyle(.secondary)
                        }
                    } else {
                        Text(model.message).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: DemoLayout.maximumContentWidth)
                .multilineTextAlignment(.center)

                HStack {
                    Button("Load REST") { model.loadRESTCharacter() }
                        .buttonStyle(.borderedProminent)
                    Button("Refresh") { model.loadRESTCharacter(cachePolicy: .networkOnly) }
                        .buttonStyle(.bordered)
                    Button("Load GraphQL") { model.loadGraphQLCharacter() }
                        .buttonStyle(.bordered)
                }

                if model.isLoading { ProgressView() }

                VStack(spacing: DemoLayout.localizationSpacing) {
                    Text("Localized NetworkError")
                        .font(.footnote.weight(.semibold))
                    Text(model.localizedErrorExample)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)

                Text("NetworkingKit on \(platformName)\nOne client · REST/GraphQL/download profiles · Metrics")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding()
            .navigationTitle("NetworkingKit Demo")
        }
    }

    /// The raw image bytes downloaded through `RawDataResponse`.
    @ViewBuilder
    private var avatar: some View {
        if let image = model.avatarData.flatMap(Image.init(imageData:)) {
            image
                .resizable()
                .scaledToFit()
                .frame(width: DemoLayout.avatarSize, height: DemoLayout.avatarSize)
                .clipShape(Circle())
                .accessibilityHidden(true)
        } else if let message = model.avatarMessage {
            Text(message).font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var platformName: String {
        #if os(macOS)
        "macOS"
        #else
        "iOS"
        #endif
    }
}

private enum DemoLayout {
    static let iconSize: CGFloat = 52
    static let avatarSize: CGFloat = 120
    static let verticalSpacing: CGFloat = 20
    static let resultSpacing: CGFloat = 6
    static let localizationSpacing: CGFloat = 4
    static let maximumContentWidth: CGFloat = 420
}

private extension Image {
    init?(imageData: Data) {
        #if os(macOS)
        guard let image = NSImage(data: imageData) else { return nil }
        self.init(nsImage: image)
        #else
        guard let image = UIImage(data: imageData) else { return nil }
        self.init(uiImage: image)
        #endif
    }
}

#Preview { ContentView() }
