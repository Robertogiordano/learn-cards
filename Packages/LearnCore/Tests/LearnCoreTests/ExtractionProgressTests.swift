import XCTest
@testable import LearnCore

final class ExtractionProgressTests: XCTestCase {
    func testGrowsAndStopsShortOfTheEnd() {
        let start = ExtractionProgress.value(step: 0, of: 1, elapsed: 0, expected: 15)
        let mid = ExtractionProgress.value(step: 0, of: 1, elapsed: 15, expected: 15)
        let late = ExtractionProgress.value(step: 0, of: 1, elapsed: 600, expected: 15)
        XCTAssertEqual(start, 0)
        XCTAssertEqual(mid, 1 - exp(-1), accuracy: 0.001)
        XCTAssertEqual(late, ExtractionProgress.ceiling)
    }

    func testSecondStepStartsHalfWay() {
        XCTAssertEqual(ExtractionProgress.value(step: 1, of: 2, elapsed: 0, expected: 10), 0.5, accuracy: 0.0001)
        XCTAssertLessThan(ExtractionProgress.value(step: 0, of: 2, elapsed: 1000, expected: 10), 0.5001)
        // Out-of-range input is clamped.
        XCTAssertLessThanOrEqual(ExtractionProgress.value(step: 5, of: 2, elapsed: -3, expected: 0), ExtractionProgress.ceiling)
    }
}
