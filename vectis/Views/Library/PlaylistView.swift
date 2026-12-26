//
//  PlaylistView.swift
//  vectis
//
//  Created by Samuel Valencia on 7/12/25.
//

import SwiftUI
import MusicKit

struct PlaylistView: View {
    
    @State var playlist: MusicItemCollection<Playlist>.Element
    
    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
	@EnvironmentObject private var libraryManager: LibraryManager
    
    init(_ playlist: MusicItemCollection<Playlist>.Element) {
        self.playlist = playlist
    }
    
    var body: some View {
        ScrollView {
            if let artwork = playlist.artwork {
                ArtworkImage(artwork, width: 225, height: 225)
                    .clipShape(.rect(cornerRadius: 20))
            }
            
            
            Text(playlist.name)
                .bold()
                .font(.title)

            if let curator = playlist.curatorName {
                Text(curator)
                    .font(.title2)
            }

            if let lastModifiedDate = playlist.lastModifiedDate {
                Text("Updated \(RelativeDateTimeFormatter().localizedString(for: lastModifiedDate, relativeTo: Date()))")
                    .font(.caption)
                    .foregroundStyle(Color.gray)
            }
            
            HStack(spacing: 16) {
                HStack(spacing: 18) {
                    if let url = playlist.url {
                        ShareLink(
                            item: url,
                            subject: Text(playlist.name),
                            message: Text("Check out \(playlist.name) on Apple Music")
                        ) {
                            Image(systemName: "square.and.arrow.up")
                                .font(.system(size: 20, weight: .semibold))
                        }
                    } else {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 20, weight: .semibold))
                    }
                }
                .padding(.leading, 10)

                Spacer()

                HStack(spacing: 16) {
                    Button {
                        Task {
                            if let tracks = playlist.tracks, let first = tracks.first {
                                await appMusicPlayer.enqueuePlaylist(playlist: tracks, firstSong: first)
                                appMusicPlayer.shuffle(true)
                                await appMusicPlayer.play()
                            }
                        }
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 20, weight: .semibold))
                    }

                    Button {
                        Task {
                            if let tracks = playlist.tracks, let first = tracks.first {
                                await appMusicPlayer.enqueuePlaylist(playlist: tracks, firstSong: first)
                                appMusicPlayer.shuffle(false)
                                await appMusicPlayer.play()
                            }
                        }
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(.black)
                            .offset(x: 1.5)
                            .frame(width: 52, height: 52)
                            .background(.pink, in: Circle())
                            .shadow(color: .pink.opacity(0.35), radius: 10, y:4)
                    }
                }
                .padding(.trailing, 10)
            }.padding(.top, 10)

            Divider()
                .padding(.top, 20)
                .padding(.leading, 20)
                .padding(.trailing, 20)
                .opacity(0.6)

            if let tracks = playlist.tracks {
                trackListView(tracks: tracks)
            }
            
            //TODO: Add an "Add Songs" button
            
            Spacer()
        }
        .task(id: playlist.id) {
            do {
                self.playlist = try await playlist.with(.tracks)
            } catch {
                print("Error fetching playlist tracks: \(error)")
            }
        }
        .padding(.leading, 10)
        .contentMargins(.bottom, 80, for: .scrollContent)
    }
    
    @ViewBuilder
    private func trackListView(tracks: MusicItemCollection<Track>) -> some View {
        VStack {
            ForEach(Array(tracks), id: \.id) { track in
                PlaylistTrackRowView(track: track, playlist: playlist)
                    .environmentObject(appMusicPlayer)
            }
        }
        HStack {
            Text(formatPlaylistDuration(tracks.count, tracks.reduce(0.0) { $0 + ($1.duration ?? 0) }))
                .font(.caption)
                .foregroundStyle(Color.gray)
            Spacer()
        }
        .padding(.top, 15)
        .padding(.bottom, 10)
        .padding(.leading, 4)
    }
    
    private func formatPlaylistDuration(_ songCount: Int, _ totalDuration: TimeInterval) -> String {
        let hours = Int(totalDuration) / 3600
        let minutes = (Int(totalDuration) % 3600) / 60
        
        let songText = songCount == 1 ? "song" : "songs"
        let hourText = hours == 1 ? "hour" : "hours"
        let minuteText = minutes == 1 ? "minute" : "minutes"
        
        if hours > 0 {
            return "\(songCount) \(songText), \(hours) \(hourText) \(minutes) \(minuteText)"
        } else {
            return "\(songCount) \(songText), \(minutes) \(minuteText)"
        }
    }
}

struct PlaylistTrackRowView: View {
    let track: Track
    let playlist: Playlist

    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
    @EnvironmentObject private var libraryManager: LibraryManager

    @State private var catalogURL: URL?
    @State private var isLoadingURL = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(action: {
                    Task {
                        await appMusicPlayer.enqueuePlaylist(playlist: playlist.tracks!, firstSong: track)
                        await appMusicPlayer.play()
                    }
                }) {
                    HStack {
                        if let trackArtwork = track.artwork {
                            ArtworkImage(trackArtwork, width: 75)
                                .frame(width: 45, height: 45)
                                .clipShape(.rect(cornerRadius: 5))
                                .padding(.trailing, 5)
                        }

                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.title)
                                .lineLimit(1)
                                .padding(.leading, 1)

                            Text(track.artistName)
                                .font(.caption)
                                .foregroundStyle(.gray)
                                .padding(.leading, 1)
                        }

                        Spacer()

                        HStack() {
//                            Menu {
//                                Button {
//                                    Task {
//                                        _ = await libraryManager.removeTrackFromPlaylist(track, playlist: playlist)
//                                    }
//                                } label: {
//                                    Label("Remove from Playlist", systemImage: "trash")
//                                }
//
//                            } label: {
//                                Image(systemName: "ellipsis")
//                                    .frame(width: 44, height: 44)
//                                    .contentShape(Rectangle())
//                            }
//                            .padding(.trailing, 15)
                        }
                    }
                }
                .foregroundStyle(.white)
            }
            .padding(.leading, 4)
            .padding(.trailing, 4)
            .padding(.bottom, 5)

            Divider()
                .padding(.leading, 76)
                .padding(.trailing, 20)
                .opacity(0.6)

        }
    }

    @MainActor
    private func fetchCatalogURL() async {
            // Prevent duplicate API calls
        guard catalogURL == nil, !isLoadingURL else { return }
        isLoadingURL = true
        defer { isLoadingURL = false }

            // First check if the track already has a URL (catalog tracks)
        if let existingURL = track.url {
            catalogURL = existingURL
            print("✅ Track already has URL: \(existingURL.absoluteString)")
            return
        }

            // If no URL, search the catalog
        do {
                // Search using both title and artist for better results
            let searchTerm = "\(track.title) \(track.artistName)"
            var searchRequest = MusicCatalogSearchRequest(term: searchTerm, types: [Song.self])
            searchRequest.limit = 10

            let searchResponse = try await searchRequest.response()

            print("🔍 Searching for: \(searchTerm)")
            print("📊 Found \(searchResponse.songs.count) results")

                // Find the matching song by comparing title and artist
            if let matchingSong = searchResponse.songs.first(where: { song in
                song.title.lowercased() == track.title.lowercased() &&
                song.artistName.lowercased() == track.artistName.lowercased()
            }) {
                    // Try to use the song's URL if available
                if let songURL = matchingSong.url {
                    catalogURL = songURL
                    print("✅ Found exact match with URL: \(songURL.absoluteString)")
                } else {
                        // Construct Apple Music universal link from song ID
                    let songID = matchingSong.id.rawValue
                    print("🔧 Raw song ID: \(songID)")
                        // Use Apple Music universal link format
                    if let constructedURL = URL(string: "https://music.apple.com/us/song/\(songID)") {
                        catalogURL = constructedURL
                        print("✅ Found exact match, constructed URL: \(constructedURL.absoluteString)")
                    } else {
                        print("❌ Failed to construct URL from ID: \(songID)")
                    }
                }
            } else if let firstResult = searchResponse.songs.first {
                    // Use first result as fallback
                if let songURL = firstResult.url {
                    catalogURL = songURL
                    print("⚠️ Using first result with URL: \(songURL.absoluteString)")
                } else {
                    var songID = firstResult.id.rawValue
                    print("🔧 Raw song ID (first result): \(songID)")
                    if songID.hasPrefix("s.") {
                        songID = String(songID.dropFirst(2))
                    }
                    if let constructedURL = URL(string: "https://music.apple.com/us/song/id\(songID)") {
                        catalogURL = constructedURL
                        print("⚠️ Using first result, constructed URL: \(constructedURL.absoluteString)")
                    } else {
                        print("❌ Failed to construct URL from ID: \(songID)")
                    }
                }
            } else {
                print("❌ No search results found")
            }

        } catch {
            print("❌ Error fetching catalog track: \(error)")
        }
    }
}
