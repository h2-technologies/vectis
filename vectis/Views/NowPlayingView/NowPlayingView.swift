//
//  NowPlayingView.swift
//  vectis
//
//  Created by Samuel Valencia on 7/29/26.
//

import SwiftUI
import MusicKit
import AVKit

struct NowPlayingView: View {

    init() {
        UITabBar.appearance().isHidden = true
    }

    @EnvironmentObject private var appMusicPlayer: AppMusicPlayer
    @Environment(\.dismiss) private var dismiss

    @State private var activeMode: CenterMode = .artwork
    @State private var isFavorited = false
    @State private var isScrubbing = false
    @State private var scrubTime: TimeInterval = 0
    @State private var volume: Double = 0.68
    @State private var lyricLines: [LyricLine] = []
    @State private var isLoadingLyrics = false
    @State private var lyricsError: String?
    @State private var fullSong: Song?

    private enum CenterMode {
        case artwork, lyrics, queue
    }

    private struct LyricLine: Identifiable, Equatable {
        let id = UUID()
        let time: TimeInterval
        let text: String
    }

    private struct LRCLibResponse: Decodable {
        let syncedLyrics: String?
        let plainLyrics: String?
    }

    private var isPlaying: Bool {
        appMusicPlayer.status == .playing
    }

    private var currentSong: Song? {
        appMusicPlayer.currentSong
    }

    private var trackDuration: TimeInterval {
        currentSong?.duration ?? 0
    }

    private var glowColor: Color {
        let activeSong = fullSong ?? appMusicPlayer.currentSong

        if let bg = activeSong?.artwork?.backgroundColor {
            return Color(bg)
        }
        return .purple
    }


    var body: some View {
        ZStack {
            ambientBackground

            VStack(spacing: 0) {
                Capsule()
                    .fill(.white.opacity(0.35))
                    .frame(width: 40, height: 5)
                    .padding(.top, 10)
                    .padding(.bottom, 8)
                    .onTapGesture { dismiss() }

                Group {
                    switch activeMode {
                    case .artwork:
                        artworkSection
                    case .lyrics:
                        lyricsSection
                    case .queue:
                        queueSection
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .animation(.easeInOut(duration: 0.25), value: activeMode)

                VStack(spacing: 24) {
                    trackInfoRow
                    scrubberSection
                    transportControls
                    volumeSlider
                    bottomActionBar
                }
                .padding(.horizontal, 28)
                .padding(.bottom, 24)
            }
            .preferredColorScheme(.dark)
            .task(id: currentSong?.id) {
                await fetchLyrics(for: currentSong)
            }
        }
            .task(id: appMusicPlayer.currentSong?.id) {
                guard let song = appMusicPlayer.currentSong else {
                    fullSong = nil
                    return
                }

                do {
                    let request = MusicCatalogResourceRequest<Song>(matching: \.id, equalTo: song.id)
                    let response = try await request.response()
                    fullSong = response.items.first ?? song

                } catch {
                    print(error)
                    fullSong = song
                }
            }
    }

    // MARK: - Ambient Background
    private var ambientBackground: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            LinearGradient(
                colors: [
                    glowColor.opacity(0.75),
                    glowColor.opacity(0.35),
                    .black.opacity(0.9)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()
            .animation(.easeInOut(duration: 0.6), value: currentSong?.id)

            Circle()
                .fill(glowColor.opacity(0.45))
                .frame(width: 320, height: 320)
                .blur(radius: 90)
                .offset(x: 120, y: -260)

            LinearGradient(
                colors: [.black.opacity(0.1), .black.opacity(0.25), .black.opacity(0.72)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()
        }
    }

    // MARK: - Center Artwork View
    private var artworkSection: some View {
        VStack {
            Group {
                if let artwork = currentSong?.artwork {
                    ArtworkImage(artwork, width: 320, height: 320)
                        .scaledToFill()
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [.indigo, .purple, .pink],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                        Image(systemName: "music.note")
                            .font(.system(size: 72, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
            }
            .frame(maxWidth: 320, maxHeight: 320)
            .aspectRatio(1, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(.white.opacity(0.2), lineWidth: 1)
            )
            .shadow(color: .black.opacity(isPlaying ? 0.55 : 0.35), radius: isPlaying ? 30 : 16, y: isPlaying ? 18 : 10)
            .scaleEffect(isPlaying ? 1.0 : 0.88)
            .animation(.spring(response: 0.45, dampingFraction: 0.72), value: isPlaying)
        }
        .padding(.horizontal, 28)
    }

    //MARK: - Lyrics view
    private var lyricsSection: some View {
        Group {
            if isLoadingLyrics {
                ProgressView()
                    .tint(.white)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if let lyricsError {
                VStack(spacing: 8) {
                    Image(systemName: "quote.bubble")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.4))
                    Text(lyricsError)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.65))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    let currentTime = ApplicationMusicPlayer.shared.playbackTime
                    let activeIndex = lyricLines.lastIndex(where: { $0.time <= currentTime }) ?? 0

                    ScrollViewReader{ proxy in
                        ScrollView(.vertical, showsIndicators: false) {
                            VStack(alignment: .leading, spacing: 20) {
                                ForEach(Array(lyricLines.enumerated()), id: \.element.id) { index, line in
                                    let isActive = (index == activeIndex)
                                    Text(line.text)
                                        .font(.title2.weight(.bold))
                                        .foregroundStyle(isActive ? .white : .white.opacity(0.38))
                                        .scaleEffect(isActive ? 1.03 : 1.0, anchor: .leading)
                                        .animation(.easeOut(duration: 0.2), value: isActive)
                                        .id(line.id)
                                        .onTapGesture {
                                            if line.time > 0 {
                                                ApplicationMusicPlayer.shared.playbackTime = line.time
                                            }
                                        }
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 28)
                            .padding(.vertical, 36)
                        }
                        .onChange(of: activeIndex) { _, newIndex in
                            guard lyricLines.indices.contains(newIndex) else { return }
                            withAnimation(.easeInOut(duration: 0.35)) {
                                proxy.scrollTo(lyricLines[newIndex].id, anchor: .center)
                            }
                        }
                    }
                }
            }
        }
    }

    //MARK: - Lyrics Fetching & LRC Parsing
    private func fetchLyrics(for song: Song?) async {
        lyricLines = []
        lyricsError = nil

        guard let song else { return }
        isLoadingLyrics = true
        defer { isLoadingLyrics = false }

        var components = URLComponents(string: "https://lrclib.net/api/get")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: song.title),
            URLQueryItem(name: "artist_name", value: song.artistName)
        ]

        guard let url = components?.url else {
            lyricsError = "Unable to build lyrics request."
            return
        }

        var searchRequest = URLRequest(url: url)
        searchRequest.setValue("Vectis (iOS)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, _) = try await URLSession.shared.data(for: searchRequest)
            let decoded = try JSONDecoder().decode(LRCLibResponse.self, from: data)

            if let synced = decoded.syncedLyrics, !synced.isEmpty {
                lyricLines = parseLRC(synced)
            } else if let plain = decoded.plainLyrics, !plain.isEmpty {
                lyricLines = plain
                    .components(separatedBy: .newlines)
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                    .filter { !$0.isEmpty }
                    .map { LyricLine(time: 0, text: $0 ) }
            } else {
                lyricsError = "No lyrics found for this song."
            }
        } catch {
            lyricsError = "No lyrics available."
        }
    }

    private func parseLRC(_ lrc: String) -> [LyricLine] {
        let pattern = #"\[(\d{2}):(\d{2}(?:\.\d{1,3})?)\]\s*(.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }

        return lrc.components(separatedBy: .newlines).compactMap { rawLine in
            let range = NSRange(rawLine.startIndex..., in: rawLine)
            guard let match = regex.firstMatch(in: rawLine, range: range),
                  let minRange = Range(match.range(at: 1), in: rawLine),
                  let secRange = Range(match.range(at: 2), in: rawLine),
                  let textRange = Range(match.range(at: 3), in: rawLine),
                  let minutes = Double(rawLine[minRange]),
                  let seconds = Double(rawLine[secRange]) else {
                return nil
            }
            let text = String(rawLine[textRange]).trimmingCharacters(in: .whitespaces)
            guard !text.isEmpty else { return nil}
            return LyricLine(time: minutes * 60 + seconds, text: text)
        }
    }

    // MARK: - Queue View
    private var queueSection: some View {
        let player = ApplicationMusicPlayer.shared
        let entries = Array(player.queue.entries)
        let currentID = player.queue.currentEntry?.id

        let currentIndex = entries.firstIndex(where: { $0.id == currentID })
        let upNextEntries: [ApplicationMusicPlayer.Queue.Entry] = {
            guard let idx = currentIndex, idx + 1 < entries.count else { return entries }
            return Array(entries[(idx + 1)...])
        }()

        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Playing Next")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("\(upNextEntries.count) \(upNextEntries.count == 1 ? "song" : "songs") up next")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }

                Spacer()

                HStack(spacing: 8) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            player.state.shuffleMode = (player.state.shuffleMode == .songs) ? .off : .songs
                        }
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(player.state.shuffleMode == .songs ? .black : .white)
                            .frame(width: 34, height: 34)
                            .background(
                                player.state.shuffleMode == .songs ? Color.white : Color.white.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                    }

                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            switch player.state.repeatMode {
                            case .none, .some(.none):
                                player.state.repeatMode = .all
                            case .some(.all):
                                player.state.repeatMode = .one
                            case .some(.one):
                                player.state.repeatMode = .none
                            @unknown default:
                                player.state.repeatMode = .none
                            }
                        }
                    } label: {
                        Image(systemName: player.state.repeatMode == .one ? "repeat.1": "repeat")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(
                                (player.state.repeatMode == .all || player.state.repeatMode == .one) ? .black : .white
                            )
                            .frame(width: 34, height: 34)
                            .background(
                                (player.state.repeatMode == .all || player.state.repeatMode == .one)
                                ? Color.white
                                : Color.white.opacity(0.16),
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                    }
                }
            }
            .padding(.horizontal, 28)


            if upNextEntries.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "list.bullet")
                        .font(.title2)
                        .foregroundStyle(.white.opacity(0.4))
                    Text("Nothing else in the queue")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.6))
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 56)
            } else {
                List {
                    ForEach(upNextEntries) { entry in
                        Button {
                            Task {
                                player.queue.currentEntry = entry
                                try? await player.play()
                            }
                        } label: {
                            HStack(spacing: 12) {
                                Group {
                                    if let artwork = entry.artwork {
                                        ArtworkImage(artwork, width: 46, height: 46)
                                            .scaledToFill()
                                    } else {
                                        ZStack {
                                            Color.white.opacity(0.12)
                                            Image(systemName: "music.note")
                                                .font(.subheadline)
                                                .foregroundStyle(.white.opacity(0.65))
                                        }
                                    }
                                }
                                .frame(width: 46, height: 46)
                                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)

                                    if let subtitle = entry.subtitle, !subtitle.isEmpty {
                                        Text(subtitle)
                                            .font(.caption)
                                            .foregroundStyle(.white.opacity(0.65))
                                            .lineLimit(1)
                                    }
                                }

                                Spacer()
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .listRowBackground(Color.clear)
                        .listRowInsets(EdgeInsets(top: 8, leading: 28, bottom: 8, trailing: 18))
                        .listRowSeparatorTint(.white.opacity(0.1))
                    }
                    .onMove { source, destination in
                        moveQueueEntries(
                            from: source,
                            to: destination,
                            currentIndex: currentIndex,
                            allEntries: entries,
                            upNextEntries: upNextEntries
                        )
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .environment(\.editMode, .constant(.active))
            }
        }
        .padding(.top, 12)
    }

    //MARK: - Queue Reordering
    private func moveQueueEntries(from source: IndexSet, to destination: Int, currentIndex: Int?, allEntries: [ApplicationMusicPlayer.Queue.Entry], upNextEntries: [ApplicationMusicPlayer.Queue.Entry]) {
        var updatedUpNext = upNextEntries
        updatedUpNext.move(fromOffsets: source, toOffset: destination)

        let player = ApplicationMusicPlayer.shared
        if let idx = currentIndex {
            let prefix = Array(allEntries[...idx])
            player.queue.entries = ApplicationMusicPlayer.Queue.Entries(prefix + updatedUpNext)
        } else {
            player.queue.entries = ApplicationMusicPlayer.Queue.Entries(updatedUpNext)
        }
    }

    // MARK: - Title, Artist, & Actions
    private var trackInfoRow: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(currentSong?.title ?? "Nothing Playing")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)

                Text(currentSong?.artistName ?? "Select a song to play")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.white.opacity(0.7))
                    .lineLimit(1)
            }

            Spacer()

        }
    }

    //MARK: - Scrubber Progress Bar
    private var scrubberSection: some View {
        VStack(spacing: 6) {
            if #available(iOS 26.0, *) {
                Slider(
                    value: Binding(
                        get: { isScrubbing ? scrubTime : ApplicationMusicPlayer.shared.playbackTime },
                        set: { newValue in
                            scrubTime = newValue
                        }
                    ),
                    in: 0...max(trackDuration, 1),
                    onEditingChanged: { editing in
                        isScrubbing = editing
                        if !editing {
                            ApplicationMusicPlayer.shared.playbackTime = scrubTime
                        }
                    }
                )
                .tint(.white)
                .sliderThumbVisibility(.hidden)
            } else {
                Slider(
                    value: Binding(
                        get: { isScrubbing ? scrubTime : ApplicationMusicPlayer.shared.playbackTime },
                        set: { newValue in
                            scrubTime = newValue
                        }
                    ),
                    in: 0...max(trackDuration, 1),
                    onEditingChanged: { editing in
                        isScrubbing = editing
                        if !editing {
                            ApplicationMusicPlayer.shared.playbackTime = scrubTime
                        }
                    }
                )
                .tint(.white)
            }

            HStack {
                Text(formatTime(isScrubbing ? scrubTime : ApplicationMusicPlayer.shared.playbackTime))
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.55))

                Spacer()

                Group {
                    if let variant = ApplicationMusicPlayer.shared.state.audioVariant {
                        switch variant {
                        case .highResolutionLossless: Text("Hi-Res Lossless")
                        case .lossless: Text("Lossless")
                        case .dolbyAtmos: Text("Dolby Atmos")
                        case .dolbyAudio: Text("Dolby Audio")
                        case .spatialAudio: Text("Spatial Audio")
                        case .lossyStereo: EmptyView()
                        @unknown default: EmptyView()
                        }
                    }
                }
                    .font(.system(size: 9, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.white.opacity(0.15), in: RoundedRectangle(cornerRadius: 4, style: .continuous))

                Spacer()

                let remaining = max(0, trackDuration - (isScrubbing ? scrubTime : ApplicationMusicPlayer.shared.playbackTime))
                Text("-\(formatTime(remaining))")
                    .font(.caption2.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(.white.opacity(0.55))
            }
        }
    }

    //MARK: - Transport Controls
    private var transportControls: some View {
        HStack(spacing: 48) {
            Button {
                Task {
                    try? await ApplicationMusicPlayer.shared.skipToPreviousEntry()
                }
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 32, weight: .semibold))
            }

            Button {
                if isPlaying {
                    appMusicPlayer.pause()
                } else {
                    Task { await appMusicPlayer.play() }
                }
            } label: {
                Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 46, weight: .semibold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 56, height: 56)
            }

            Button {
                Task { await appMusicPlayer.skipToNext() }
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 32, weight: .semibold))
            }
        }
        .foregroundStyle(.white)
    }

    //MARK: - Volume Slider
    private var volumeSlider: some View {
        HStack(spacing: 12) {
            Image(systemName: "speaker.fill")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))

            if #available(iOS 26.0, *) {
                Slider(value: $volume, in: 0...1)
                    .tint(.white.opacity(0.9))
                    .sliderThumbVisibility(.hidden)
            } else {
                Slider(value: $volume, in: 0...1)
                    .tint(.white.opacity(0.9))
            }

            Image(systemName: "speaker.wave.3.fill")
                .font(.caption2)
                .foregroundStyle(.white.opacity(0.55))
        }
    }

    //MARK: - Bottom Action Bar
    private var bottomActionBar: some View {
        HStack {
            Spacer()

            Button {
                activeMode = (activeMode == .lyrics) ? .artwork : .lyrics
            } label: {
                Image(systemName: "quote.bubble")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(activeMode == .lyrics ? .white : .white.opacity(0.65))
                    .frame(width: 40, height: 40)
                    .background(activeMode == .lyrics ? .white.opacity(0.22) : .clear, in: Circle())
            }

            Spacer()

            AirPlayButton().frame(width: 40, height: 40)

            Spacer()

            Button {
                activeMode = (activeMode == .queue) ? .artwork : .queue
            } label: {
                Image(systemName: "list.bullet")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(activeMode == .queue ? .white : .white.opacity(0.65))
                    .frame(width: 40, height: 40)
                    .background(activeMode == .queue ? .white.opacity(0.22) : .clear, in: Circle())
            }

            Spacer()
        }
    }

    //MARK: - Helpers
    private func formatTime(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite && seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        let m = total / 60
        let s = total % 60
        return String(format: "%d:%02d", m, s)
    }
}

struct AirPlayButton: UIViewRepresentable {
    var tintColor: UIColor = UIColor.white.withAlphaComponent(0.65)
    var activeTintColor: UIColor = .systemBlue

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.tintColor = tintColor
        picker.activeTintColor = activeTintColor
        picker.backgroundColor = .clear
        picker.prioritizesVideoDevices = false
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.tintColor = tintColor
        uiView.activeTintColor = activeTintColor
    }
}


#Preview {
    NowPlayingView()
}
