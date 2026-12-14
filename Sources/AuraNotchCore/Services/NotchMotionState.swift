import Foundation

/// High-frequency visual animation state isolated from `AuraNotchStore`.
///
/// Keeping spectrum bars and pet walk coordinates in a dedicated `ObservableObject` prevents
/// the 180ms animation timer from invalidating and redrawing unrelated views (Todos, Calendar,
/// Studio Console, AI Chat, File Shelf) across the application.
@MainActor
public final class NotchMotionState: ObservableObject {
    public static let idleSpectrumBars: [Double] = [0.18, 0.24, 0.16, 0.28, 0.20, 0.22, 0.15, 0.19]

    @Published public var audioSpectrumBars: [Double] = NotchMotionState.idleSpectrumBars
    @Published public var petHorizontalOffset: Double = -48.0
    @Published public var petMovingRight: Bool = true

    private var wavePhase: Double = 0.0
    private var isAtIdleBars: Bool = true

    public init() {}

    /// Updates the 8 spectrum bars either from real audio synthesizer RMS energy or,
    /// for external players without raw PCM access, a smooth multi-harmonic wave.
    /// When playback stops, resets to idle bars once and avoids redundant SwiftUI publishes.
    public func tickSpectrum(isPlaying: Bool, realSynthBars: [Double]?) {
        guard isPlaying else {
            if !isAtIdleBars {
                audioSpectrumBars = Self.idleSpectrumBars
                isAtIdleBars = true
            }
            return
        }

        isAtIdleBars = false
        if let realBars = realSynthBars, realBars.count == 8 {
            // Smooth interpolation so the bars feel responsive yet organic
            audioSpectrumBars = zip(audioSpectrumBars, realBars).map { prev, target in
                let blended = prev * 0.35 + target * 0.65
                return min(max(blended, 0.14), 0.98)
            }
        } else {
            wavePhase += 0.42
            audioSpectrumBars = (0..<8).map { idx in
                let offset = Double(idx) * 0.72
                let primary = (sin(wavePhase + offset) + 1.0) * 0.5
                let harmonic = (cos(wavePhase * 1.65 - offset * 0.85) + 1.0) * 0.5
                let value = 0.20 + primary * 0.48 + harmonic * 0.26
                return min(max(value, 0.16), 0.96)
            }
        }
    }

    public func tickPet(enabled: Bool) {
        guard enabled else { return }
        let step = 2.4
        if petMovingRight {
            petHorizontalOffset += step
            if petHorizontalOffset >= 52.0 {
                petMovingRight = false
            }
        } else {
            petHorizontalOffset -= step
            if petHorizontalOffset <= -52.0 {
                petMovingRight = true
            }
        }
    }
}
