import XCTest
@testable import Tablekeep

final class ParsingAndTimerTests: XCTestCase {
    func testDurationDetection() {
        XCTAssertEqual(RecipeTextUtilities.duration(in: "Bake for 25 minutes"), 1500)
        XCTAssertEqual(RecipeTextUtilities.duration(in: "Chill for 2 hours"), 7200)
        XCTAssertNil(RecipeTextUtilities.duration(in: "Cook until golden"))
    }

    func testEndTimestampTimerSurvivesTimePassing() {
        let start = Date(timeIntervalSince1970: 1_000)
        let timer = KitchenTimer(label: "Pie", originalDuration: 600, endDate: start.addingTimeInterval(600))
        XCTAssertEqual(timer.remaining(at: start.addingTimeInterval(125)), 475, accuracy: 0.001)
        XCTAssertTrue(timer.isFinished(at: start.addingTimeInterval(601)))
    }
}
