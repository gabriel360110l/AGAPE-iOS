import Foundation

/**
 * The stop of the day: one earlier stop the reader has already walked, offered again on the play page. It is chosen
 * from the day of `TrustedClock` (whole days of trusted time, see `TrustedClock.day`), so moving the phone's clock or
 * time zone does not bring a new one; the same day always gives the same stop. (DailyStop.kt)
 *
 * It is only an invitation to look back. Playing it is an ordinary replay with the ordinary rules: no extra talents,
 * no extra hearts, no bonus of any kind, and nothing is lost by leaving it.
 */
enum DailyStop {
    /** Three stars, the most a level can give (see `Stars`). */
    private static let full = 3

    /**
     * Today's stop, or nil when there is nothing to look back on yet. Stops with fewer than three stars come first,
     * so the day's stop is one that can still grow; once every walked stop has three stars, any walked stop can be
     * the day's stop. Milestones and the reader's current stop are left out: the current stop already has its own
     * button.
     */
    static func pick(_ worlds: [World], _ stars: [String: Int], day: Int) -> Level? {
        let current = GamePath.currentStop(worlds, stars)?.id
        let walked = worlds.flatMap(\.levels).filter { !$0.milestone && $0.id != current && (stars[$0.id] ?? 0) > 0 }
        if walked.isEmpty { return nil }
        let growing = walked.filter { (stars[$0.id] ?? 0) < full }
        let pool = growing.isEmpty ? walked : growing
        return pool[floorMod(mix(day), pool.count)]
    }

    /**
     * Spreads neighbouring days over the list, so tomorrow is not simply the next stop along the path. The same
     * 64-bit arithmetic as Android (wrapping multiplication, logical shifts, the low 32 bits).
     */
    static func mix(_ day: Int) -> Int {
        var x = UInt64(bitPattern: Int64(day)) &* UInt64(bitPattern: -0x61c8_8646_80b5_83eb)
        x ^= x >> 31
        x = x &* UInt64(bitPattern: -0x4b47_d5b1_b4f8_a5c5)
        let low = Int32(truncatingIfNeeded: x ^ (x >> 29))
        return Int(low & Int32.max)
    }

    private static func floorMod(_ a: Int, _ n: Int) -> Int { ((a % n) + n) % n }
}
