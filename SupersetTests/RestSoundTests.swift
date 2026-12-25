//
//  RestSoundTests.swift
//  SupersetTests
//

import AVFoundation
import CoreHaptics
import Foundation
import Testing
@testable import Superset

@MainActor
struct RestSoundTests {
    @Test func levelsRunFromSilentToFull() {
        let volumes = AppSettings.soundLevels.map(RestSound.volume)
        #expect(volumes.first == 0)
        #expect(volumes.last == 1)
        #expect(volumes == volumes.sorted() && Set(volumes).count == 11)
    }

    /// iOS falls back to its own sound, without an error, when a file is missing.
    @Test(arguments: ["rest-countdown.caf", RestSound.overFile, RestSound.silentFile])
    func theSoundsAreInTheApp(_ name: String) {
        #expect(Bundle.main.url(forResource: name, withExtension: nil) != nil)
    }

    /// iOS refuses a pattern with a mistake in it, and then there would be no taps at all.
    @Test func theRumbleOutlastsTheRest() throws {
        #expect(try RestRumble.pattern().duration > RestSound.lead + 0.5)
    }

    /// Three ticks a second apart, then the end right where the rest is over.
    @Test func theLastNoteStartsAtTheEnd() throws {
        let url = try #require(Bundle.main.url(forResource: "rest-countdown", withExtension: "caf"))
        let file = try AVAudioFile(forReading: url)
        let rate = file.processingFormat.sampleRate
        let buffer = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: AVAudioFrameCount(file.length)))
        try file.read(into: buffer)
        let samples = UnsafeBufferPointer(start: try #require(buffer.floatChannelData)[0], count: Int(buffer.frameLength))

        func loudness(at second: Double) -> Float {
            let first = Int(second * rate)
            return samples[first..<first + Int(0.03 * rate)].map(abs).max() ?? 0
        }
        for second in [0, 1, 2, RestSound.lead] { #expect(loudness(at: second) > 0.3) }
        for second in [0.9, 1.9, 2.9] { #expect(loudness(at: second) < 0.02) }
    }
}
