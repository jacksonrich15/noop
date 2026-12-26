import XCTest
@testable import StrandAnalytics

final class WearableScoresTests: XCTestCase {
    // Expected values computed independently with wearable5.0 f2963c1 score_formulas.py.
    func testReferenceValues() throws {
        let bpm: [Double] = [65,89,103,116,148,174,164,142,128,102]
        let load = try XCTUnwrap(WearableScores.load(minutes: Array(repeating: bpm, count: 12).flatMap { $0 },
                                                       rest: 55, maximum: 189, liftingOrSkiing: [28]))
        XCTAssertEqual(load.strain, 16.7481208208451, accuracy: 1e-9)
        XCTAssertEqual(load.zones, [48,24,24,0,24,0])
        XCTAssertEqual(WearableScores.strainMinutes(12.3) * 60000, 1267088.4420440258, accuracy: 1e-6)
        XCTAssertEqual(WearableScores.debt(need: 493, asleep: 410, score: 87, night: 8) * 60000, 3201428, accuracy: 1e-6)
        let score = try XCTUnwrap(WearableScores.performance(asleep: 410, need: 493, consistency: 85))
        XCTAssertEqual(score, 88.036355581811, accuracy: 1e-9)
        let recovery = try XCTUnwrap(WearableScores.recovery(previous: [42,50,49,58,65,45,37,40,61,52],
                                                              hrv: 56, sleep: 87, consistency: 84))
        XCTAssertEqual(recovery, 76.42552175787102, accuracy: 1e-9)
    }

    func testColdStartAndMissingData() throws {
        XCTAssertNil(WearableScores.load(minutes: [], rest: 50, maximum: 190))
        XCTAssertNil(WearableScores.load(minutes: [120], rest: 60, maximum: 60))
        XCTAssertNil(WearableScores.performance(asleep: 0, need: 480, consistency: nil))
        XCTAssertNil(WearableScores.recovery(previous: Array(repeating: 60, count: 9) + [0], hrv: 55, sleep: 80, consistency: nil))
        let first = try XCTUnwrap(WearableScores.night(asleep: 390, baseline: 480, debtMinutes: 0,
            nap: 30, strain: nil, consistency: nil, previous: [], hrv: nil, number: 1))
        XCTAssertEqual(first.need, 450)
        XCTAssertEqual(first.nextDebt, 30)
        XCTAssertNil(first.recovery)
        XCTAssertEqual(WearableScores.debt(need: 720, asleep: 10, score: 4, night: 12), 127.8)
        XCTAssertEqual(WearableScores.debt(need: 480, asleep: 490, score: 95, night: 8), 0)
        XCTAssertEqual(WearableScores.performance(asleep: 40, need: 480, consistency: nil), 0)
    }
}
