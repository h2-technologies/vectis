//
//  HomeView.swift
//  vectis
//
//  Created by Samuel Valencia on 7/2/25.
//

import MusicKit
import SwiftUI

struct HomeView: View {
	@State var data: MusicItemCollection<MusicPersonalRecommendation> = []
	@State private var isLoading: Bool = false
	
	@EnvironmentObject private var appMusicPlayer: AppMusicPlayer

    var greetingTitle: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 0..<12: return "Good morning"
        case 12..<18: return "Good afternoon"
        default: return "Good evening"
        }
    }

	var body: some View {
		NavigationStack {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 28) {
                    HStack(alignment: .center, spacing: 12) {
                        Text(greetingTitle)
                            .font(.system(size: 28, weight: .bold))
                            .lineLimit(1)

                        Spacer()

                        Button {

                        } label: {
                            Image(systemName: "person.crop.circle.fill")
                                .foregroundStyle(.white)
                                .frame(width: 36, height: 36)
                                .background(LinearGradient(
                                    colors: [.indigo, .pink],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                ))
                                .clipShape(Circle())
                                .overlay(Circle().stroke(.white.opacity(0.25), lineWidth: 1.5))
                                .shadow(radius: 4)
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    if isLoading {
                        ProgressView("Loading recommendations")
                            .frame(maxWidth: .infinity, minHeight: 200)
                    } else {
                        ForEach(Array(data.enumerated()), id: \.element.id) { index, recommendation in
                            recommendationShelf(for: recommendation, isHero: index == 0)
                        }
                    }
                }
                .padding(.bottom, 24)
            }
            .toolbar(.hidden, for: .navigationBar)
		}
		.task {
			// Load recently played and top picks once on appear (if not already loaded)
			if data.isEmpty {
				await loadData()
			}
		}
	}

    @ViewBuilder
    private func recommendationShelf(for recommendation: MusicPersonalRecommendation, isHero: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 4) {
                Text(recommendation.title ?? "For You")
                    .font(.title3.weight(.bold))
            }
            .padding(.horizontal, 20)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(recommendation.items, id: \.id) { item in
                        switch item {
                        case .album(let album):
                            NavigationLink(destination: AlbumView(album)) {
                                VStack(alignment: .leading) {
                                    ArtworkImage(album.artwork!, width: 170, height: 170).cornerRadius(10)

                                    if album.title.count > 20 {
                                        Text(album.title.prefix(20) + "...")
                                            .font(.subheadline)
                                            .lineLimit(1)
                                            .foregroundStyle(.white)
                                    } else {
                                        Text(album.title)
                                            .font(.subheadline)
                                            .lineLimit(1)
                                            .foregroundStyle(.white)
                                    }

                                    Text(album.artistName)
                                        .font(.caption)
                                        .foregroundStyle(.gray)
                                }
                            }
                        case .playlist(let playlist):
                            NavigationLink(destination: PlaylistView(playlist)) {
                                VStack(alignment: .leading) {
                                    if playlist.artwork != nil {
                                        ArtworkImage(playlist.artwork!, width: 170, height: 170).cornerRadius(10)
                                    }

                                    Text(playlist.name)
                                        .font(.subheadline)
                                        .lineLimit(1)
                                        .foregroundStyle(.white)

                                    Text(playlist.curatorName ?? "")
                                        .font(.caption)
                                        .foregroundStyle(.gray)

                                }
                            }

                        case .station(let station):
                            VStack(alignment: .leading) {
                                ArtworkImage(station.artwork!, width: 170, height: 170).cornerRadius(10)

                                if station.name.count > 20 {
                                    Text(station.name.prefix(20) + "...")
                                        .font(.subheadline)
                                        .lineLimit(1)
                                        .foregroundStyle(.white)
                                } else {
                                    Text(station.name)
                                        .font(.subheadline)
                                        .lineLimit(1)
                                        .foregroundStyle(.white)
                                }
                                Text("Radio Station")
                                    .font(.caption)
                                    .foregroundStyle(.gray)
                            }.onTapGesture {
                                Task {
                                    appMusicPlayer.enqueueStation(station)
                                    await appMusicPlayer.play()
                                }


                            }

                        default:
                            EmptyView()
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

	@MainActor
	func loadData() async {
		isLoading = true
		defer { isLoading = false }
		
		do {
			let response = try await MusicPersonalRecommendationsRequest().response()
			
			data = response.recommendations
			
		} catch {
			print("Failed to load data: \(error)")
		}
	}
	
}


#Preview {
	HomeView()
}
