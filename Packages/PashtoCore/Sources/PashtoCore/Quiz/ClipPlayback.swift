import Foundation

/// Which clip is playing, and which player owns it.
///
/// `begin` replaces the clip. `finish` clears it only when the player that
/// ended is the current one, so a callback from an older player leaves the
/// newer clip alone. `stop` and `fail` clear whatever is playing.
public struct ClipPlayback<Clip: Equatable & Sendable, Player: Equatable & Sendable>: Equatable, Sendable {
    public private(set) var clip: Clip?
    private var current: Player?

    public init() {}

    public func isPlaying(_ clip: Clip) -> Bool {
        self.clip == clip
    }

    public mutating func begin(_ clip: Clip, player: Player) {
        self.clip = clip
        current = player
    }

    public mutating func stop() {
        clear()
    }

    public mutating func fail() {
        clear()
    }

    /// Finish or a decode error. An older player does not clear a newer clip.
    public mutating func finish(player: Player) {
        guard current == player else { return }
        clear()
    }

    private mutating func clear() {
        clip = nil
        current = nil
    }
}
