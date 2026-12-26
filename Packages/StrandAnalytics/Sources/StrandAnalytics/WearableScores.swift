import Foundation

/// Optional iPhone comparison, never persisted to a NOOP score or exported.
/// Adapted from LeonardSEO/wearable5.0 f2963c1 re/score_formulas.py and majcheradam/whoop-formulas.
/// See StrandiOS/Resources/WearableNotices.txt. Minutes throughout unless specified.
public enum WearableScores {
    public struct Load: Sendable {
        public let strain: Double
        /// Minutes by mean HR, including zone zero. An approximation of second-level zones.
        public let zones: [Int]
    }

    public static func load(minutes: [Double], rest: Double, maximum: Double,
                            liftingOrSkiing: [Double] = []) -> Load? {
        guard rest >= 25, maximum <= 250, maximum > rest else { return nil }
        var total = 0.0
        var zones = Array(repeating: 0, count: 6)
        let edges = [40.0, 60, 70, 80, 90]
        for bpm in minutes where (25...250).contains(bpm) {
            let r = min(1.1, max(-0.29, (bpm - rest) / (maximum - rest)))
            let zone = edges.firstIndex(where: { r * 100 < $0 }) ?? 5
            zones[zone] += 1
            let gate = max(-50, min(50, (0.323484997 - r) / 0.015))
            total += exp(5.991151 * (r - 0.5)) / (1 + exp(gate))
        }
        guard zones.contains(where: { $0 > 0 }) else { return nil }
        for duration in liftingOrSkiing where duration.isFinite {
            total += 2.13351306 * max(0, duration - 12)
        }
        return Load(strain: min(21, 3.756623 + 8.531223 * log1p(0.010644 * total)), zones: zones)
    }

    public static func strainMinutes(_ strain: Double) -> Double {
        102 / (1 + exp((17 - min(21, max(0, strain))) / 3.5))
    }

    public static func debt(need: Double, asleep: Double, score: Double, night: Int) -> Double {
        let fraction = night >= 7 && score >= 77 ? 9.0 / 14 : 0.5
        return min(7668000, max(0, floor(fraction * (need - asleep) * 60000))) / 60000
    }

    public static func performance(asleep: Double, need: Double, consistency: Double?) -> Double? {
        guard asleep.isFinite, need.isFinite, asleep > 0, need > 0 else { return nil }
        let ratio = asleep / need
        let score = 94.81929 - 4.67893 * pow(ratio, -2.88390) + 0.23588 * (timing(consistency) - 80)
        return max(0, min(100, score))
    }

    private static func timing(_ x: Double?) -> Double {
        guard let x, x > 0, x <= 100 else { return 80 }
        return x
    }

    public static func recovery(previous: [Double], hrv: Double, sleep: Double,
                                consistency: Double?) -> Double? {
        // Keep the cold start explicit. Never fill missing HRV with a population average.
        let history = previous.filter { $0.isFinite && $0 > 0 }.suffix(30).map { log($0) }
        guard history.count >= 10, hrv > 0, hrv.isFinite, sleep.isFinite else { return nil }
        func median(_ data: [Double]) -> Double {
            let sorted = data.sorted()
            return (sorted[sorted.count / 2] + sorted[(sorted.count - 1) / 2]) / 2
        }
        let week = log(hrv) - median(Array(history.suffix(7)))
        let month = log(hrv) - median(history)
        let mean = history.reduce(0, +) / Double(history.count)
        let squares = history.reduce(0.0) { $0 + ($1 - mean) * ($1 - mean) }
        let spread = max(0.001, sqrt(squares / Double(history.count - 1)))
        let q = (sleep - 75) / 10
        var z = 0.630701 + 2.959245 * week + 5.13287 * week * week
        z += 3.871758 * month * month + 0.512569 * month / spread
        z -= 1.217057 * max(month - week, 0) + 0.62106 * log(spread / 0.15)
        z += 0.196624 * q + 0.197666 * min(q + 1, 0)
        z -= 0.119744 * (timing(consistency) - 60) / 20
        return 100 / (1 + exp(-z))
    }

    public struct NightScore: Sendable {
        public let need, score, nextDebt: Double
        public let recovery: Double?
    }

    public static func night(asleep: Double, baseline: Double, debtMinutes: Double, nap: Double,
                             strain: Double?, consistency: Double?, previous: [Double], hrv: Double?,
                             number: Int) -> NightScore? {
        let need = baseline + debtMinutes + (strain.map { strainMinutes($0) } ?? 0) - max(0, nap)
        guard let score = performance(asleep: asleep, need: need, consistency: consistency) else { return nil }
        let next = debt(need: need, asleep: asleep, score: score, night: number)
        let recoveryScore = hrv.flatMap { recovery(previous: previous, hrv: $0, sleep: score, consistency: consistency) }
        return NightScore(need: need, score: score, nextDebt: next, recovery: recoveryScore)
    }
}
