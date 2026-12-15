import Foundation

/// The model does not report progress, so each extraction's bar is an estimate: every step
/// gets an equal slice, filled quickly at first and then more slowly, never reaching its end
/// until the step is really over.
public enum ExtractionProgress {
    /// The bar stops short of the end until the answer arrives.
    public static let ceiling = 0.95

    /// Progress from 0 to 1 while step `step` (from 0) of `steps` has run for `elapsed` seconds,
    /// for a step that usually takes about `expected` seconds.
    public static func value(step: Int, of steps: Int, elapsed: TimeInterval, expected: TimeInterval) -> Double {
        let count = max(steps, 1)
        let index = min(max(step, 0), count - 1)
        let time = max(elapsed, 0)
        // About 63% of the slice after the expected time, 86% after twice as long.
        let within = 1 - exp(-time / max(expected, 1))
        let slice = 1 / Double(count)
        return min((Double(index) + within) * slice, ceiling)
    }
}
