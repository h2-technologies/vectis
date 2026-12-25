//
//  harmonyApp.swift
//  harmony
//
//  Created by Samuel Valencia on 7/2/25.
//

import SwiftUI
import MusicKit

@main
struct vectisApp: App {
    @StateObject private var appMusicPlayer = AppMusicPlayer()
	@StateObject private var libraryManager = LibraryManager()
    
    var body: some Scene {
        WindowGroup {
            MainView()
                .environmentObject(appMusicPlayer)
				.environmentObject(libraryManager)
                .task {
                    let authorization = await MusicAuthorization.request()
					if authorization == .authorized {
						appMusicPlayer.startObserving()
					} else if authorization == .denied {
                        //TODO: Implement alert
                    }
                }
        }
    }
}

struct MainView: View {
    
    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
	@EnvironmentObject private var libraryManager: LibraryManager
	
    @State private var showNowPlaying = false
    
    var body: some View {
        ZStack(alignment: .bottom) {
            TabView {
                Tab("Home", systemImage: "house") {
                    HomeView()
                }
                Tab("Library", systemImage: "play.square.stack") {
                    LibraryView()
                }
                Tab("Search", systemImage: "magnifyingglass") {
                    SearchView()
                }
            }
            
            NowPlayingWidget(showNowPlaying: $showNowPlaying)
                .padding(.bottom, 60)
            
        }
        .sheet(isPresented: $showNowPlaying) {
            NowPlayingSheetView()
                .environmentObject(appMusicPlayer)
				.environmentObject(libraryManager)
        }
    }
}

struct NowPlayingWidget: View {
    
    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
    @Binding var showNowPlaying: Bool
    
    var body: some View {
        HStack(spacing: 12) {
            artworkView
                .frame(width: 44, height: 44)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .shadow(color: .black.opacity(0.18), radius: 4, y: 2)

            VStack(alignment: .leading, spacing: 2) {
                if let song = appMusicPlayer.currentSong {
                    Text(song.title)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(.primary)

                    Text(song.artistName)
                        .font(.caption)
                        .lineLimit(1)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Nothing Playing")
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                        .foregroundStyle(.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 16) {
                Button {
                    if appMusicPlayer.status == .playing {
                        appMusicPlayer.pause()
                    } else {
                        Task {
                            await appMusicPlayer.play()
                        }
                    }
                } label: {
                    Image(systemName: appMusicPlayer.status == .playing ? "pause.fill" : "play.fill")
                        .font(.title3)
                        .contentTransition(.symbolEffect(.replace))
                }
                .disabled(appMusicPlayer.currentSong == nil)

                Button {
                    Task {
                        await appMusicPlayer.skipToNext()
                    }
                } label: {
                    Image(systemName: "forward.fill")
                        .font(.title3)
                }
                .disabled(appMusicPlayer.currentSong == nil)
            }
            .foregroundStyle(.primary)
            .padding(.trailing, 4)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .modifier(LiquidGlassBarModifier())
        .padding(.horizontal, 12)
        .contentShape(Rectangle())
        .onTapGesture {
            if appMusicPlayer.currentSong != nil {
                showNowPlaying = true
            }
        }
    }

    @ViewBuilder
    private var artworkView: some View {
        if let artwork = appMusicPlayer.currentSong?.artwork {
            ArtworkImage(artwork, width: 44, height: 44)
        } else {
            ZStack {
                Color(.secondarySystemFill)
                Image(systemName: "music.note")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private struct LiquidGlassBarModifier: ViewModifier {
        func body(content: Content) -> some View {
            if #available(iOS 26, *) {
                content
                    .glassEffect(.regular.interactive(), in: Capsule())
            } else {
                content
                    .background {
                        Capsule(style: .continuous)
                            .fill(.ultraThinMaterial)
                            .shadow(color: .black.opacity(0.15), radius: 12, y: 6)
                    }
                    .overlay {
                        Capsule(style:.continuous)
                            .strokeBorder(.primary.opacity(0.08), lineWidth: 0.5)
                    }
            }
        }
    }
}

#Preview {
    MainView()
}
