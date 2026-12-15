import Foundation
import AppKit

@MainActor
public final class MusicNowPlayingService {
    /// Dedicated background serial queue so NSAppleScript IPC never stalls the UI main thread.
    private static let appleScriptQueue = DispatchQueue(label: "com.auranotch.applescript", qos: .utility)

    private let synth = AmbientAudioSynthesizer()
    public private(set) var currentPreset: AmbientSoundscapePreset = .midnightRain
    public private(set) var track: NowPlayingTrack
    private var customLyricsOverride: [LyricLine]? = nil
    private var externalPollTickCounter: Int = 0
    private var isPollingExternalApp: Bool = false
    private var lyricsCache: [String: [LyricLine]] = [:]
    private var inflightLyricsQueries: Set<String> = []

    /// Exposes real-time synthesized RMS spectrum bars when the built-in ambient engine is playing.
    public func sampleLiveSpectrumBars() -> [Double]? {
        synth.sampleSpectrumBars()
    }

    public init() {
        let initialPreset = AmbientSoundscapePreset.midnightRain
        self.track = NowPlayingTrack(
            title: initialPreset.title,
            artist: initialPreset.artist,
            album: "AuraNotch 流光声域",
            durationSeconds: 42.0,
            elapsedSeconds: 0.0,
            isPlaying: false,
            sourceName: "内置心流声场",
            accentHex: initialPreset.accentHex,
            lyrics: LRCParser.parse(initialPreset.defaultLyricsLRC)
        )
    }

    public func selectPreset(_ preset: AmbientSoundscapePreset, autoPlay: Bool = true) {
        currentPreset = preset
        customLyricsOverride = nil
        let parsedLyrics = LRCParser.parse(preset.defaultLyricsLRC)
        track = NowPlayingTrack(
            title: preset.title,
            artist: preset.artist,
            album: "AuraNotch 流光声域",
            durationSeconds: 42.0,
            elapsedSeconds: 0.0,
            isPlaying: autoPlay,
            sourceName: "内置心流声场",
            accentHex: preset.accentHex,
            lyrics: parsedLyrics
        )
        if autoPlay {
            synth.start(preset: preset)
        } else {
            synth.stop()
        }
    }

    public func togglePlayPause(preferredSource: MusicPlayerSource) {
        if track.sourceName == "Apple Music" {
            runAppleScriptSilently("tell application \"Music\" to playpause")
            track.isPlaying.toggle()
            return
        } else if track.sourceName == "Spotify" {
            runAppleScriptSilently("tell application \"Spotify\" to playpause")
            track.isPlaying.toggle()
            return
        }

        if track.isPlaying {
            synth.stop()
            track.isPlaying = false
        } else {
            synth.start(preset: currentPreset)
            track.isPlaying = true
        }
    }

    public func nextTrack() {
        if track.sourceName == "Apple Music" {
            runAppleScriptSilently("tell application \"Music\" to next track")
            return
        } else if track.sourceName == "Spotify" {
            runAppleScriptSilently("tell application \"Spotify\" to next track")
            return
        }

        let all = AmbientSoundscapePreset.allCases
        if let idx = all.firstIndex(of: currentPreset) {
            let next = all[(idx + 1) % all.count]
            selectPreset(next, autoPlay: track.isPlaying)
        }
    }

    public func previousTrack() {
        if track.sourceName == "Apple Music" {
            runAppleScriptSilently("tell application \"Music\" to previous track")
            return
        } else if track.sourceName == "Spotify" {
            runAppleScriptSilently("tell application \"Spotify\" to previous track")
            return
        }

        let all = AmbientSoundscapePreset.allCases
        if let idx = all.firstIndex(of: currentPreset) {
            let prev = all[(idx - 1 + all.count) % all.count]
            selectPreset(prev, autoPlay: track.isPlaying)
        }
    }

    public func setVolume(_ volume: Float) {
        synth.volume = max(0.0, min(1.0, volume))
    }

    public func updateCustomLyrics(_ rawLRC: String) {
        let parsed = LRCParser.parse(rawLRC)
        if !parsed.isEmpty {
            customLyricsOverride = parsed
            track.lyrics = parsed
        }
    }

    public func tick(deltaSeconds: Double, preferredSource: MusicPlayerSource, onExternalTrackUpdate: (@MainActor (NowPlayingTrack) -> Void)? = nil) {
        externalPollTickCounter += 1
        // Throttle off-main-thread AppleScript external player polling to every 4 ticks when synth is idle
        if !synth.isRunning && !isPollingExternalApp && (preferredSource == .autoDetect || preferredSource == .appleMusic || preferredSource == .spotify) {
            if externalPollTickCounter % 4 == 0 {
                let runningBundleIds = Set(NSWorkspace.shared.runningApplications.compactMap { $0.bundleIdentifier })
                let checkAppleMusic = (preferredSource == .autoDetect || preferredSource == .appleMusic) && runningBundleIds.contains("com.apple.Music")
                let checkSpotify = (preferredSource == .autoDetect || preferredSource == .spotify) && runningBundleIds.contains("com.spotify.client")

                if checkAppleMusic || checkSpotify {
                    isPollingExternalApp = true
                    Task { [weak self] in
                        let polled = await Self.pollExternalMusicAppOffMainThread(
                            checkAppleMusic: checkAppleMusic,
                            checkSpotify: checkSpotify
                        )
                        await MainActor.run {
                            guard let self else { return }
                            self.isPollingExternalApp = false
                            guard !self.synth.isRunning else { return }
                            if var externalTrack = polled {
                                let cacheKey = "\(externalTrack.artist):::\(externalTrack.title)"
                                if let customLyrics = self.customLyricsOverride, !customLyrics.isEmpty {
                                    externalTrack.lyrics = customLyrics
                                } else if let cached = self.lyricsCache[cacheKey], !cached.isEmpty {
                                    externalTrack.lyrics = cached
                                } else {
                                    self.fetchOnlineLyricsIfNeeded(title: externalTrack.title, artist: externalTrack.artist, cacheKey: cacheKey)
                                }
                                self.track = externalTrack
                                onExternalTrackUpdate?(externalTrack)
                            } else if self.track.isPlaying && (self.track.sourceName == "Apple Music" || self.track.sourceName == "Spotify") {
                                self.track.isPlaying = false
                                onExternalTrackUpdate?(self.track)
                            }
                        }
                    }
                }
            }
        }

        if let customLyrics = customLyricsOverride, !customLyrics.isEmpty, track.lyrics != customLyrics {
            track.lyrics = customLyrics
        }

        if track.isPlaying {
            track.elapsedSeconds += deltaSeconds
            if track.elapsedSeconds >= track.durationSeconds {
                track.elapsedSeconds = track.elapsedSeconds.truncatingRemainder(dividingBy: track.durationSeconds)
            }
        }
    }

    private func fetchOnlineLyricsIfNeeded(title: String, artist: String, cacheKey: String) {
        guard !inflightLyricsQueries.contains(cacheKey) else { return }
        inflightLyricsQueries.insert(cacheKey)

        Task { [weak self] in
            let fetchedLRC = await Self.requestLyricsFromLRCLIB(title: title, artist: artist)
            await MainActor.run {
                guard let self else { return }
                defer { self.inflightLyricsQueries.remove(cacheKey) }
                if let rawLRC = fetchedLRC, !rawLRC.isEmpty {
                    let parsed = LRCParser.parse(rawLRC)
                    if !parsed.isEmpty {
                        if self.lyricsCache.count >= 64, let firstKey = self.lyricsCache.keys.first {
                            self.lyricsCache.removeValue(forKey: firstKey)
                        }
                        self.lyricsCache[cacheKey] = parsed
                        if self.track.title == title && self.track.artist == artist && self.customLyricsOverride == nil {
                            self.track.lyrics = parsed
                        }
                    }
                }
            }
        }
    }

    private static func requestLyricsFromLRCLIB(title: String, artist: String) async -> String? {
        var comps = URLComponents(string: "https://lrclib.net/api/get")
        comps?.queryItems = [
            URLQueryItem(name: "track_name", value: title),
            URLQueryItem(name: "artist_name", value: artist)
        ]
        guard let url = comps?.url else { return nil }

        var req = URLRequest(url: url)
        req.timeoutInterval = 4.0
        req.setValue("AuraNotch/1.1 (https://github.com/wushaonan/AuraNotch)", forHTTPHeaderField: "User-Agent")

        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                return nil
            }
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] {
                if let synced = json["syncedLyrics"] as? String, !synced.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    return synced
                }
                if let plain = json["plainLyrics"] as? String, !plain.isEmpty {
                    return plain
                }
            }
        } catch {
            // Network failure or sandboxed; fall back gracefully
        }
        return nil
    }

    private static func pollExternalMusicAppOffMainThread(
        checkAppleMusic: Bool,
        checkSpotify: Bool
    ) async -> NowPlayingTrack? {
        await withCheckedContinuation { continuation in
            appleScriptQueue.async {
                if checkAppleMusic {
                    let script = """
                    tell application "Music"
                        if player state is playing then
                            return (name of current track) & "|||" & (artist of current track) & "|||" & (album of current track) & "|||" & (duration of current track as string) & "|||" & (player position as string)
                        end if
                    end tell
                    return ""
                    """
                    if let out = executeAppleScriptReturningString(script), !out.isEmpty {
                        let parts = out.components(separatedBy: "|||")
                        if parts.count >= 5 {
                            let title = parts[0]
                            let artist = parts[1]
                            let album = parts[2]
                            let dur = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 180.0
                            let pos = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0.0
                            let track = NowPlayingTrack(
                                title: title,
                                artist: artist,
                                album: album,
                                durationSeconds: dur,
                                elapsedSeconds: pos,
                                isPlaying: true,
                                sourceName: "Apple Music",
                                accentHex: "#FA2D48",
                                lyrics: LRCParser.parse("""
                                [00:00.00]🎵 正在播放：\(title) - \(artist)
                                [00:06.00]来自专辑《\(album)》 · Apple Music 实时同步
                                [00:12.00]流光声域已连接，尽享沉浸式律动体验
                                """)
                            )
                            continuation.resume(returning: track)
                            return
                        }
                    }
                }

                if checkSpotify {
                    let script = """
                    tell application "Spotify"
                        if player state is playing then
                            return (name of current track) & "|||" & (artist of current track) & "|||" & (album of current track) & "|||" & ((duration of current track) / 1000 as string) & "|||" & (player position as string)
                        end if
                    end tell
                    return ""
                    """
                    if let out = executeAppleScriptReturningString(script), !out.isEmpty {
                        let parts = out.components(separatedBy: "|||")
                        if parts.count >= 5 {
                            let title = parts[0]
                            let artist = parts[1]
                            let album = parts[2]
                            let dur = Double(parts[3].replacingOccurrences(of: ",", with: ".")) ?? 180.0
                            let pos = Double(parts[4].replacingOccurrences(of: ",", with: ".")) ?? 0.0
                            let track = NowPlayingTrack(
                                title: title,
                                artist: artist,
                                album: album,
                                durationSeconds: dur,
                                elapsedSeconds: pos,
                                isPlaying: true,
                                sourceName: "Spotify",
                                accentHex: "#1DB954",
                                lyrics: LRCParser.parse("""
                                [00:00.00]🎧 Spotify 正在播放：\(title)
                                [00:06.00]歌手：\(artist) · 专辑《\(album)》
                                [00:12.00]AuraNotch 流光声域实时歌词同步中
                                """)
                            )
                            continuation.resume(returning: track)
                            return
                        }
                    }
                }

                continuation.resume(returning: nil)
            }
        }
    }

    private func runAppleScriptSilently(_ source: String) {
        Self.appleScriptQueue.async {
            var error: NSDictionary?
            if let script = NSAppleScript(source: source) {
                _ = script.executeAndReturnError(&error)
            }
        }
    }

    nonisolated private static func executeAppleScriptReturningString(_ source: String) -> String? {
        var error: NSDictionary?
        guard let script = NSAppleScript(source: source) else { return nil }
        let desc = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return desc.stringValue
    }
}
