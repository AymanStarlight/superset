//
//  RestSound.swift
//  Superset
//
//  The last three seconds of a rest tick, and its end sounds different (ADR 0014). Plays
//  next to the user's own music, which gets quieter for a moment.
//

import AVFoundation

enum RestSound {
    /// How long before the end the ticks start.
    static let lead: TimeInterval = 3
    /// For alerts of iOS itself, which have no volume of their own. They have to be in the
    /// app under these names.
    nonisolated static let overFile = "rest-over.caf"
    /// Without any sound, iOS doesn't buzz either.
    nonisolated static let silentFile = "silence.caf"

    private static let player = Bundle.main.url(forResource: "rest-countdown", withExtension: "caf")
        .flatMap { try? AVAudioPlayer(contentsOf: $0) }
    /// Loops silence for the whole rest. A locked iPhone doesn't let an app start playing, but
    /// what was already playing may go on, and so may the countdown.
    private static let keeper = Bundle.main.url(forResource: "silence", withExtension: "caf")
        .flatMap { try? AVAudioPlayer(contentsOf: $0) }
    /// Which countdown the players belong to. A new rest can begin before the old one is
    /// done cleaning up.
    private static var current = UUID()
    /// Lets go of the music once the sound has ended.
    private static var release: Task<Void, Never>?

    static var isPlaying: Bool { player?.isPlaying == true }

    /// We hear loudness in steps, not evenly: at half the power a sound isn't half as loud.
    static func volume(level: Int) -> Float {
        pow(Float(level) / Float(AppSettings.soundLevels.upperBound), 1.5)
    }

    /// Waits for the last seconds of a rest and plays them. Has to begin while the app is in
    /// front. Cancelling it before the end, because the rest was stopped or paused, also stops
    /// the sound.
    static func countDown(to end: Date, level: Int) async {
        let id = UUID()
        current = id
        player?.stop()
        release?.cancel()
        await release?.value
        guard level > 0, end.timeIntervalSinceNow > 0, !Task.isCancelled else { return stop(id) }
        do {
            await setActive(true, quietsMusic: false)
            keeper?.numberOfLoops = -1
            keeper?.play()
            // Early: getting the audio ready takes a moment, up to half a second. And without a
            // tolerance of zero, iOS may wake us later to save power.
            let start = end.timeIntervalSinceNow - lead - 1
            try await Task.sleep(for: .seconds(max(0, start)), tolerance: .zero)
            await setActive(true, quietsMusic: true)
            try Task.checkCancellation()
            play(until: end, level: level)
            try await Task.sleep(for: .seconds(max(0, end.timeIntervalSinceNow)))
        } catch {
            // The end of the rest also cancels this. That sound should ring out.
            if end.timeIntervalSinceNow > 0.1 { return stop(id) }
        }
        finish(id)
    }

    /// The whole countdown, to hear how loud it is. Returns once it has ended.
    static func test(until end: Date, level: Int) async {
        await countDown(to: end, level: level)
        await release?.value
    }

    /// Turning the wheel during a test.
    static func changeLevel(to level: Int) { player?.setVolume(volume(level: level), fadeDuration: 0.1) }

    private static func play(until end: Date, level: Int) {
        guard let player, end.timeIntervalSinceNow > 0 else { return }
        player.volume = volume(level: level)
        player.prepareToPlay()
        // Coming in late, for a rest that's almost over, it skips the ticks that have passed.
        let wait = end.timeIntervalSinceNow - lead
        player.currentTime = max(0, -wait)
        player.play(atTime: player.deviceCurrentTime + max(0, wait))
    }

    private static func stop(_ id: UUID) {
        guard id == current else { return }
        player?.stop()
        finish(id)
    }

    /// Gives the music back its volume, once the last note is over.
    private static func finish(_ id: UUID) {
        guard id == current else { return }
        release = Task {
            while isPlaying, !Task.isCancelled { try? await Task.sleep(for: .seconds(0.1)) }
            // Not if the next countdown is already on its way.
            guard !Task.isCancelled else { return }
            keeper?.stop()
            await setActive(false, quietsMusic: false)
        }
    }

    /// Off the main actor, because iOS may take a moment for it.
    @concurrent private static func setActive(_ isActive: Bool, quietsMusic: Bool) async {
        let session = AVAudioSession.sharedInstance()
        if isActive {
            // `playback` also sounds with the ring switch on silent: in a gym it usually is,
            // and the app has a volume of its own.
            try? session.setCategory(.playback, options: quietsMusic ? [.mixWithOthers, .duckOthers] : .mixWithOthers)
            try? session.setActive(true)
        } else {
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
