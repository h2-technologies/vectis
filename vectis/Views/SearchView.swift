//
//  SearchView.swift
//  vectis
//
//  Created by Samuel Valencia on 10/27/25.
//

import SwiftUI
import MusicKit

struct SearchView: View {
    
    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
    @Namespace private var modeAnimation

    @State private var searchText: String = ""
    @State private var songs: [Song] = []
    @State private var filteredSongs: [Song] = []
    @State private var isLoading: Bool = false
    @State private var searchTask: Task<Void, Never>?
    @State private var songsLoaded: Bool = false
    @State private var searchMode: SearchMode = .library
    @FocusState private var isSearchFieldFocused: Bool
    
    enum SearchMode: String, CaseIterable, Identifiable{
        case library = "Library"
        case appleMusic = "Apple Music"

        var id: String { rawValue }
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Title
            Text("Search")
                .font(.system(size: 32, weight: .bold))
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 10)

            // MARK: - Search Bar and Cancel
            HStack(spacing: 10) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.gray)
                    TextField("Search songs, artists, albums...", text: $searchText)
                        .textFieldStyle(PlainTextFieldStyle())
                        .focused($isSearchFieldFocused)
                        .onChange(of: searchText) {
                            performSearch(query: searchText)
                        }
                        .submitLabel(.search)
                        .onSubmit {
                            isSearchFieldFocused = false
                        }
                        .autocorrectionDisabled()

                    if !searchText.isEmpty {
                        Button(action: {
                            searchText = ""
                            filteredSongs = []
                        }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.gray)
                        }
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .modifier(LiquidGlassCapsuleModifier())

                if isSearchFieldFocused || !searchText.isEmpty {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            searchText = ""
                            filteredSongs = []
                            isSearchFieldFocused = false
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(width: 38, height: 38)
                            .modifier(LiquidGlassCapsuleModifier())
                    }
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                }

            }
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .animation(.easeInOut(duration: 0.22), value: isSearchFieldFocused)

            liquidGlassModeBar
                .padding(.horizontal, 20)
                .padding(.bottom, 12)
            
            // Results
            SearchResultsView(
                isLoading: isLoading,
                searchText: searchText,
                filteredSongs: filteredSongs,
                appMusicPlayer: appMusicPlayer
            )
        }
    }

    //MARK: - Liquid Glass Tabs
    private var liquidGlassModeBar: some View {
        HStack(spacing: 4) {
            ForEach(SearchMode.allCases) { mode in
                let isSelected = (searchMode == mode)
                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.78)) {
                        searchMode = mode
                    }
                    if !searchText.isEmpty {
                        performSearch(query: searchText)
                    }
                } label: {
                    Text(mode.rawValue)
                        .font(.subheadline.weight(isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                Capsule(style: .continuous)
                                    .fill(.primary)
                                    .matchedGeometryEffect(id: "ACTIVE_SEARCH_MODE", in: modeAnimation)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .modifier(LiquidGlassCapsuleModifier())
    }

    @MainActor
    func loadLibrarySongs() async {
        isLoading = true
        do {
            let request = MusicLibraryRequest<Song>()
            let response = try await request.response()
            self.songs = response.items.compactMap { $0 as Song }
        } catch {
            print("Error fetching songs: \(error)")
        }
        isLoading = false
    }

    func performSearch(query: String) {
        // Cancel any existing search task
        searchTask?.cancel()
        
        // If query is empty, clear results immediately
        guard !query.isEmpty else {
            filteredSongs = []
            return
        }
        
        searchTask = Task {
            // Debounce: wait 300ms before performing search
            try? await Task.sleep(nanoseconds: 300_000_000) // 0.3 seconds
            
            // Check if task was cancelled
            guard !Task.isCancelled else { return }
            
            await MainActor.run {
                self.isLoading = true
            }
            
            let results: [Song]
            
            if searchMode == .library {
                // Search user's library
                if !songsLoaded {
                    await loadLibrarySongs()
                    songsLoaded = true
                }
                
                // Capture songs array on main thread before going to background
                let songsToSearch = self.songs
                
                // Perform filtering off the main thread
                results = await Task.detached {
                    let filtered = songsToSearch.filter { song in
                        song.title.localizedCaseInsensitiveContains(query) ||
                        song.artistName.localizedCaseInsensitiveContains(query) ||
                        song.albumTitle?.localizedCaseInsensitiveContains(query) ?? false
                    }
                    
                    // Sort by relevance: title matches first, then artist, then album
                    return filtered.sorted { song1, song2 in
                        let song1TitleMatch = song1.title.localizedCaseInsensitiveContains(query)
                        let song2TitleMatch = song2.title.localizedCaseInsensitiveContains(query)
                        let song1ArtistMatch = song1.artistName.localizedCaseInsensitiveContains(query)
                        let song2ArtistMatch = song2.artistName.localizedCaseInsensitiveContains(query)
                        
                        // Both match title - sort alphabetically by title
                        if song1TitleMatch && song2TitleMatch {
                            return song1.title.localizedCaseInsensitiveCompare(song2.title) == .orderedAscending
                        }
                        // Only song1 matches title
                        if song1TitleMatch { return true }
                        // Only song2 matches title
                        if song2TitleMatch { return false }
                        
                        // Both match artist - sort alphabetically by title
                        if song1ArtistMatch && song2ArtistMatch {
                            return song1.title.localizedCaseInsensitiveCompare(song2.title) == .orderedAscending
                        }
                        // Only song1 matches artist
                        if song1ArtistMatch { return true }
                        // Only song2 matches artist
                        if song2ArtistMatch { return false }
                        
                        // Both match album (or neither) - sort alphabetically by title
                        return song1.title.localizedCaseInsensitiveCompare(song2.title) == .orderedAscending
                    }
                }.value
            } else {
                // Search Apple Music catalog
                do {
                    var request = MusicCatalogSearchRequest(term: query, types: [Song.self])
                    request.limit = 25
                    let response = try await request.response()
                    
                    results = Array(response.songs)
                } catch {
                    print("Error searching Apple Music: \(error)")
                    results = []
                }
            }
            
            // Update UI on main thread
            guard !Task.isCancelled else { return }
            await MainActor.run {
                self.filteredSongs = results
                self.isLoading = false
            }
        }
    }
}

// MARK: - Search Results View
struct SearchResultsView: View {
    let isLoading: Bool
    let searchText: String
    let filteredSongs: [Song]
    let appMusicPlayer: AppMusicPlayer
    
    var body: some View {
        if isLoading {
            Spacer()
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle())
                .scaleEffect(1.5)
                .frame(maxWidth: .infinity)
            Spacer()
        } else if searchText.isEmpty {
            // Empty state
            Spacer()
            VStack(spacing: 10) {
                Image(systemName: "music.note.list")
                    .font(.system(size: 60))
                    .foregroundColor(.gray)
                Text("Search your library")
                    .font(.headline)
                    .foregroundColor(.gray)
                Text("Find songs, artists, and albums")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity)
            Spacer()
        } else if filteredSongs.isEmpty {
            // No results
            Spacer()
            VStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 60))
                    .foregroundColor(.gray)
                Text("No results found")
                    .font(.headline)
                    .foregroundColor(.gray)
                Text("Try a different search term")
                    .font(.caption)
                    .foregroundColor(.gray)
            }
            .frame(maxWidth: .infinity)
            Spacer()
        } else {
            // Results list
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    Text("\(filteredSongs.count) song\(filteredSongs.count == 1 ? "" : "s")")
                        .font(.caption)
                        .foregroundColor(.gray)
                        .padding(.horizontal)
                        .padding(.bottom, 10)
                    
                    ForEach(filteredSongs, id: \.id) { song in
                        SearchSongRow(song: song, isLast: song.id == filteredSongs.last?.id, appMusicPlayer: appMusicPlayer, allSongs: filteredSongs)
                    }
                }
            }
        }
    }
}

// MARK: - Search Song Row
struct SearchSongRow: View {
    let song: Song
    let isLast: Bool
    let appMusicPlayer: AppMusicPlayer
    let allSongs: [Song]
    
    var body: some View {
        Button(action: {
            Task {
                let musicCollection = MusicItemCollection(allSongs)
                await appMusicPlayer.enqueuePlaylist(playlist: musicCollection, firstSong: song)
                await appMusicPlayer.play()
            }
        }) {
            HStack(spacing: 12) {
                // Album Artwork
                if let artwork = song.artwork {
                    ArtworkImage(artwork, width: 50, height: 50)
                        .frame(width: 50, height: 50)
                        .cornerRadius(5)
                } else {
                    Rectangle()
                        .fill(Color.gray.opacity(0.3))
                        .frame(width: 50, height: 50)
                        .cornerRadius(5)
                        .overlay(
                            Image(systemName: "music.note")
                                .foregroundColor(.gray)
                        )
                }
                
                // Song Info
                VStack(alignment: .leading, spacing: 4) {
                    Text(song.title)
                        .lineLimit(1)
                        .foregroundColor(.white)
                    Text(song.artistName)
                        .font(.caption)
                        .foregroundColor(.gray)
                        .lineLimit(1)
                    if let albumTitle = song.albumTitle {
                        Text(albumTitle)
                            .font(.caption2)
                            .foregroundColor(.gray.opacity(0.8))
                            .lineLimit(1)
                    }
                }
                
                Spacer()
                
                // Menu Button
                Button(action: {
                    //TODO: Add action menu
                    print("Menu for \(song.title)")
                }) {
                    Image(systemName: "ellipsis")
                        .foregroundColor(.gray)
                }
                .padding(.trailing, 5)
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
        .buttonStyle(PlainButtonStyle())
        
        // Divider
        if !isLast {
            Rectangle()
                .frame(height: 1)
                .foregroundStyle(Color(red: 69/255, green: 74/255, blue: 82/255))
                .padding(.leading, 74)
                .padding(.trailing, 16)
        }
    }
}

//MARK: - Liquid Glass Modifier
private struct LiquidGlassCapsuleModifier: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26, *) {
            content.glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content.background {
                Capsule(style: .continuous)
                    .fill(.ultraThinMaterial)
                    .shadow(color: .black.opacity(0.08), radius: 8, y:3)
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(.primary.opacity(0.08), lineWidth: 0.5)
            }
        }
    }
}

#Preview {
    SearchView()
}
