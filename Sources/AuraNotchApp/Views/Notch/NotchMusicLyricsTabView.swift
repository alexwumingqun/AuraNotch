import SwiftUI
import AuraNotchCore

public struct NotchMusicLyricsTabView: View {
    @ObservedObject public var store: AuraNotchStore

    public init(store: AuraNotchStore) {
        self.store = store
    }

    public var body: some View {
        let accentColor = Color(hex: store.nowPlaying.accentHex)
        let lyricState = store.currentAndNextLyric

        HStack(spacing: 12) {
            // Left: Vinyl / Soundscape Player Controls
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [accentColor, accentColor.opacity(0.35), Color.black],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .frame(width: 58, height: 58)
                            .shadow(color: accentColor.opacity(0.45), radius: 8)

                        // Animated Spectrum Bars inside album art (isolated high-frequency observer)
                        NotchAlbumSpectrumBars(motion: store.motion)
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.nowPlaying.title)
                            .font(.system(size: 13, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text("\(store.nowPlaying.artist) · \(store.nowPlaying.sourceName)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.65))
                            .lineLimit(1)

                        // Preset switcher pills
                        HStack(spacing: 4) {
                            ForEach(AmbientSoundscapePreset.allCases) { preset in
                                Button {
                                    store.selectSoundscapePreset(preset, autoPlay: true)
                                } label: {
                                    Text(String(preset.title.prefix(4)))
                                        .font(.system(size: 9, weight: .semibold))
                                        .foregroundStyle(store.currentSoundscapePreset == preset ? .white : .white.opacity(0.6))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            Capsule()
                                                .fill(store.currentSoundscapePreset == preset ? accentColor.opacity(0.55) : Color.white.opacity(0.08))
                                        )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Progress bar
                GeometryReader { geo in
                    let fraction = min(max(store.nowPlaying.elapsedSeconds / max(1, store.nowPlaying.durationSeconds), 0), 1)
                    ZStack(alignment: .leading) {
                        Capsule()
                            .fill(Color.white.opacity(0.12))
                            .frame(height: 4)
                        Capsule()
                            .fill(accentColor)
                            .frame(width: geo.size.width * fraction, height: 4)
                    }
                }
                .frame(height: 5)

                // Playback controls + Volume + Danmaku Toggle
                HStack(spacing: 12) {
                    Button {
                        store.previousMusicTrack()
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.togglePlayPauseMusic()
                    } label: {
                        Image(systemName: store.nowPlaying.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                            .font(.system(size: 26))
                            .foregroundStyle(accentColor)
                    }
                    .buttonStyle(.plain)

                    Button {
                        store.nextMusicTrack()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.85))
                    }
                    .buttonStyle(.plain)

                    Spacer()

                    HStack(spacing: 4) {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(.white.opacity(0.6))
                        Slider(value: $store.musicVolume, in: 0...0.8)
                            .frame(width: 68)
                    }
                }

                HStack(spacing: 8) {
                    Toggle("紧凑态歌词", isOn: $store.settings.showLyricsInCompact)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))

                    Toggle("左下角歌词弹幕", isOn: $store.settings.enableBottomLeftLyricDanmaku)
                        .toggleStyle(.checkbox)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .frame(width: 280)
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.white.opacity(0.06))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.10), lineWidth: 0.8)
                    )
            )

            // Right: Immersive Flowing Lyrics Stage ("新增沉浸式流光歌词组件" & "显示下一句歌词")
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Label("沉浸式流光歌词", systemImage: "captions.bubble.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(accentColor)
                    Spacer()
                    Menu {
                        ForEach(MusicPlayerSource.allCases) { src in
                            Button(src.title) {
                                store.settings.preferredMusicSource = src
                            }
                        }
                    } label: {
                        Text(store.settings.preferredMusicSource.title)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.72))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.white.opacity(0.08)))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }

                Spacer(minLength: 0)

                // Current Lyric Line (Glowing highlight)
                VStack(alignment: .leading, spacing: 8) {
                    Text(lyricState.current?.text ?? "流光声域就绪 · 点击播放开启沉浸心流")
                        .font(.system(size: 15, weight: .heavy, design: .rounded))
                        .foregroundStyle(
                            LinearGradient(
                                colors: [.white, accentColor],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .shadow(color: accentColor.opacity(0.55), radius: 6)
                        .lineLimit(2)

                    if let nextLine = lyricState.next {
                        HStack(spacing: 5) {
                            Text("下一句")
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(accentColor)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1.5)
                                .background(Capsule().fill(accentColor.opacity(0.18)))
                            Text(nextLine.text)
                                .font(.system(size: 11.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.52))
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 0)

                // Mini scrolling lyric timeline
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(Array(store.nowPlaying.lyrics.enumerated()), id: \.element.id) { idx, line in
                            Text(line.text)
                                .font(.system(size: 9.5, weight: idx == lyricState.index ? .bold : .regular))
                                .foregroundStyle(idx == lyricState.index ? .white : .white.opacity(0.45))
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(
                                    Capsule()
                                        .fill(idx == lyricState.index ? accentColor.opacity(0.32) : Color.white.opacity(0.04))
                                )
                        }
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [accentColor.opacity(0.16), Color.white.opacity(0.04)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(accentColor.opacity(0.28), lineWidth: 1)
                }
            )
        }
    }
}

private struct NotchAlbumSpectrumBars: View {
    @ObservedObject var motion: NotchMotionState

    var body: some View {
        HStack(alignment: .bottom, spacing: 2.5) {
            ForEach(0..<6, id: \.self) { idx in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.white.opacity(0.92))
                    .frame(width: 3, height: max(6, motion.audioSpectrumBars[idx] * 34))
                    .animation(.easeInOut(duration: 0.16), value: motion.audioSpectrumBars[idx])
            }
        }
    }
}
