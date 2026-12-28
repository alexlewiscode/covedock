import Foundation
import Synchronization
import Testing
@testable import CoveMetrics
@testable import CovePlayback

private struct Player: MusicTransport {
    let current: PlaybackState
    func state() -> PlaybackState { current }
    func send(_ action: PlaybackAction) -> PlaybackState {
        #expect(action == current.action)
        return action == .play ? .playing : .paused
    }
}

@Test func playbackCapabilities() async {
    for state in [PlaybackState.disconnected, .denied, .unavailable] {
        let player = MusicPlayer(transport: Player(current: state))
        #expect(state.action == nil)
        #expect(await player.perform(.play) == state)
        #expect(await player.perform(.pause) == state)
    }
    let paused = MusicPlayer(transport: Player(current: .paused))
    #expect(await paused.perform(.play) == .playing)
    let playing = MusicPlayer(transport: Player(current: .playing))
    #expect(await playing.perform(.pause) == .paused)
    #expect(await playing.perform(.play) == .playing)
}

@Test func cpuCounterWrapAndUnits() {
    let old = Counters(user: .max, system: 0, idle: 5, nice: 0, wiredBytes: 0)
    let new = Counters(user: 0, system: 1, idle: 11, nice: 0, wiredBytes: 0)
    #expect(new.busy(since: old) == 25)
    #expect(new.busy(since: new) == nil)
}

@Test @MainActor func hiddenStopsSampling() async throws {
    var count = 0
    var samples: [SystemMetrics] = []
    let sampler = MetricSampler(interval: .milliseconds(10), read: {
        count += 1
        return Counters(user: UInt32(count), system: 0, idle: UInt32(count), nice: 0, wiredBytes: 2_147_483_648)
    }, publish: { if let value = $0 { samples.append(value) } })
    #expect(count == 0)
    sampler.setVisible(true)
    sampler.setVisible(true)
    for _ in 0..<100 where count < 2 { try await Task.sleep(for: .milliseconds(10)) }
    sampler.setVisible(false)
    let stopped = count
    try await Task.sleep(for: .milliseconds(50))
    #expect(count == stopped)
    #expect(samples.first?.busyPercent == nil)
    #expect(samples.last?.busyPercent == 50)
    #expect(samples.last?.wiredGiB == 2)
}

private final class DelayedPlayer: MusicTransport {
    let sent = Synchronization.Mutex(false)
    func state() -> PlaybackState { sent.withLock { $0 ? .playing : .paused } }
    func send(_ action: PlaybackAction) -> PlaybackState {
        sent.withLock { flag in
            #expect(!flag)
            flag = true
        }
        return .paused
    }
}

@Test func delayedAcknowledgementReadsAgainWithoutReplaying() async {
    let player = MusicPlayer(transport: DelayedPlayer())
    #expect(await player.perform(.play) == .playing)
}

@Test func boundedMusicMetadata() throws {
    let value = try #require(PlaybackSnapshot(track: String(repeating: "a", count: 300), artist: "Example",
        position: 15, duration: 60, artwork: Data(count: 1_048_577)))
    #expect(value.track.count == 160)
    #expect(value.artwork == nil)
    #expect(value.progress == 0.25)
    let decoder = JSONDecoder()
    #expect(try decoder.decode(PlaybackSnapshot.self, from: JSONEncoder().encode(value)) == value)
    for json in [#"{"version":2,"track":"A","artist":"B"}"#,
                 #"{"version":1,"track":"A","artist":"B","progress":2}"#] {
        #expect(throws: (any Error).self) { try decoder.decode(PlaybackSnapshot.self, from: Data(json.utf8)) }
    }
}
