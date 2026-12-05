import Foundation

/// Decides when a reading from the camera can be trusted.
///
/// One frame can be misread, so a reading is accepted only after several frames
/// gave exactly the same one. That alone does not protect the names: they are
/// covered by no check digit, and a misread name (a filler read as `K`, say) can
/// come back often enough to be accepted while other frames show the right one.
/// The document number and the dates are covered by check digits, so two valid
/// readings that agree on those are the same document; when such readings
/// disagree on the name, the name is in doubt, and the scan goes on until one
/// name is clearly ahead. A name that stays in doubt is accepted after a few
/// seconds all the same, marked so that the user can be asked to check it.
///
/// Feed it every reading of the camera, on one queue:
///
///     var votes = FrameVotes<MRZResult>.forDocuments()
///     if let decision = votes.add(result) { /* show decision.reading; stop the camera */ }
///
/// It knows nothing about MRZKit itself: what makes two readings the same
/// document, what their names are and which readings passed all their checks is
/// told to it, which also makes it easy to test.
struct FrameVotes<Reading: Hashable> {
    struct Decision {
        let reading: Reading
        /// Frames disagreed on the name and none won clearly: ask the user to check it.
        let nameWasContested: Bool
    }

    /// Identical frames needed for a reading that passed all its checks.
    var cleanVotesNeeded = 3
    /// Identical frames needed for any other reading (to be shown with a warning).
    var otherVotesNeeded = 6
    /// How long a name in doubt may hold up the scan, in seconds.
    var patience: TimeInterval = 4

    private let document: (Reading) -> String
    private let names: (Reading) -> String
    private let isClean: (Reading) -> Bool
    private var votes: [Reading: Int] = [:]
    /// When a second name was first seen for a document.
    private var contestedSince: [String: Date] = [:]

    /// - Parameters:
    ///   - document: what the check digits protect (number and dates): equal for readings of one document.
    ///   - names: the names as read.
    ///   - isClean: whether the reading passed all its checks.
    init(document: @escaping (Reading) -> String, names: @escaping (Reading) -> String, isClean: @escaping (Reading) -> Bool) {
        self.document = document
        self.names = names
        self.isClean = isClean
    }

    /// Forgets everything, for a new scan.
    mutating func reset() {
        votes = [:]
        contestedSince = [:]
    }

    /// Counts one more frame; returns the reading to accept, or nil to go on scanning.
    mutating func add(_ reading: Reading, at now: Date = Date()) -> Decision? {
        // Readings that compare equal may still differ in what takes no part in the comparison
        // (whether the names were found in print): the latest frame's is the one kept.
        votes[reading] = (votes.removeValue(forKey: reading) ?? 0) + 1
        guard isClean(reading) else {
            return votes[reading, default: 0] >= otherVotesNeeded ? Decision(reading: reading, nameWasContested: false) : nil
        }
        // Every clean reading of this document, and how many frames gave each name.
        let key = document(reading)
        let same = votes.filter { isClean($0.key) && document($0.key) == key }
        var perName: [String: Int] = [:]
        for (other, count) in same { perName[names(other), default: 0] += count }
        if perName.count > 1, contestedSince[key] == nil { contestedSince[key] = now }

        guard let leading = perName.max(by: { ($0.value, $0.key) < ($1.value, $1.key) }),
              let winner = same.filter({ names($0.key) == leading.key }).max(by: { $0.value < $1.value }),
              winner.value >= cleanVotesNeeded else { return nil }
        let runnerUp = perName.filter { $0.key != leading.key }.values.max() ?? 0
        // No other name was seen, or this one is well ahead (4 frames to 1, 6 to 2, ...).
        if runnerUp == 0 || leading.value >= 2 * runnerUp + 2 {
            return Decision(reading: winner.key, nameWasContested: false)
        }
        if let since = contestedSince[key], now.timeIntervalSince(since) >= patience {
            return Decision(reading: winner.key, nameWasContested: true)
        }
        return nil
    }
}
