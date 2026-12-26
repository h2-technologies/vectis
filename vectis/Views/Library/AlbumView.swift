//
//  AlbumView.swift
//  vectis
//
//  Created by Samuel Valencia on 10/1/25.
//

import SwiftUI
import MusicKit

struct AlbumView: View {
    
    @State var album: Album
	@State var fullAlbum: Album?
    
    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
    
    init(_ album: Album) {
        self.album = album
    }
    
    var body: some View {
        ScrollView {
            VStack {
                if let artwork = album.artwork {
                    ArtworkImage(artwork, width: 225, height: 225)
                        .cornerRadius(20)
                }

                Text(album.title)
                    .bold()
                    .font(.title)
                    .multilineTextAlignment(.center)

                Text(album.artistName)
                    .font(.title2)

                HStack {
                    if let genre = album.genreNames.first {
                        Text(genre)
                        
                    }

                    Text("\u{00B7}")

                    if let releaseYear = album.releaseDate?.formatted(.dateTime.year()) {
                        Text(releaseYear)

                    }

                    if let format = album.audioVariants?.last {
                        //TODO: Figure out how to display badges
                        switch(format) {
                        case .lossless: Text("Lossless")
                        case .dolbyAtmos: Text("Dolby Atmos")
                        default: Text("")
                        }
                    }
                }
                .foregroundStyle(.gray)
                .font(.caption)

                HStack(spacing: 16) {
                    HStack(spacing:18) {
                        if let url = album.url {
                            ShareLink(
                                item: url,
                                subject: Text(album.title),
                                message: Text("Check out \(album.title) on Apple Music")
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
                                if let tracks = album.tracks, let first = tracks.first {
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
                                if let tracks = album.tracks, let first = tracks.first {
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
                }
                .padding(.top, 10)

                Divider()
                    .padding(.leading, 76)
                    .padding(.trailing, 20)
                    .opacity(0.6)

                if let tracks = album.tracks {
                    VStack {
                        ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                            Button(action: {
                                Task {
                                    await appMusicPlayer.enqueuePlaylist(playlist: tracks, firstSong: track)
                                    await appMusicPlayer.play()
                                }
                            }) {
                                VStack {
                                    Text("\(index + 1)") // Track number
                                        .foregroundStyle(.gray)
                                        .fontWeight(.light)
                                        .monospacedDigit()
                                        .frame(width: 24, alignment: .trailing)
                                }


                                Text(track.title)
                                    .lineLimit(1)

                                Spacer()

//                                Button(action: {
//                                    print("Menu")
//                                }) {
//                                    Image(systemName: "ellipsis")
//                                }
//                                .padding(.trailing, 5)

                            }
                            .frame(height: 30)
                            .padding(.leading, 4)
                            .padding(.trailing, 4)
                            .padding(.bottom, 2.5)
                            .foregroundStyle(.white)

                            Divider()
                        }


                        let totalDuration = tracks.reduce(0.0) { $0 + ($1.duration ?? 0) }
                        VStack(alignment: .leading) {
                            if (fullAlbum != nil) {
                                if (fullAlbum!.trackCount != tracks.count) {
                                    NavigationLink(destination: AlbumView(fullAlbum!)) {
                                        Text("Show Complete Album")
                                    }
                                }
                            }
                            Text(formatAlbumDuration(tracks.count, totalDuration))
                                .font(.caption)
                                .foregroundStyle(Color.gray)
                            Text(album.copyright ?? "")
                                .font(.caption)
                                .foregroundStyle(Color.gray)
                            Spacer()
                        }
                        .padding(.top, 15)
                        .padding(.bottom, 10)
                        .padding(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    Spacer()
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, 12)
            
            
        }
        .task(id: album.id) {
            do {
                self.album = try await album.with(.tracks)
				let request = MusicCatalogSearchRequest(term: album.title, types: [Album.self])
				let response = try await request.response()
				self.fullAlbum = response.albums.filter { $0.artistName == album.artistName }.first
				
            } catch {
                print("Error fetching album tracks: \(error)")
            }
        }
        
    }
    
    private func formatAlbumDuration(_ songCount: Int, _ duration: TimeInterval) -> String {
        let totalSeconds = Int(duration)
        let hours = totalSeconds / 3600
        let minutes = (totalSeconds % 3600) / 60
        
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
