// The haze against fx.js haze() (E; architecture.md 9.6): 24x32 cells read at their centres, clear below 90/255,
// measured on every sixth move and on lift, done at .55. ios/tools/vectors/haze.json holds the web's numbers, read
// from fx.js and opening.js by make-vectors.mjs.

import Foundation
import Testing
@testable import StillburnKit
import StillburnRules

private struct HazeFile: Decodable {
    let need: Double
    let brushMin: Double
    let brushShare: Double
    let step: Double
    let columns: Int
    let rows: Int
    let clearBelow: Double
    let measureEvery: Int
    let centre: Double
    let veil: Double
    let blobs: Int
    let finishDelay: Double
}

@Test func theHazeUsesTheWebsNumbers() throws {
    let web = try Vectors.load("haze.json", as: HazeFile.self)
    #expect(HazeGrid.need == web.need)
    #expect(HazeGrid.columns == web.columns && HazeGrid.rows == web.rows)
    #expect(HazeGrid.clearBelow == web.clearBelow && HazeGrid.measureEvery == web.measureEvery)
    #expect(HazeGrid.step == web.step && HazeGrid.centre == web.centre && HazeGrid.veil == web.veil)
    #expect(HazeGrid.cloudCount == web.blobs)
    let wide: Double = max(web.brushMin, 300 * web.brushShare)
    #expect(HazeGrid(width: 300, height: 400).brush == wide)
    #expect(HazeGrid(width: 200, height: 266).brush == web.brushMin)
    let grid = HazeGrid(width: 300, height: 400)
    #expect(grid.alpha.count == 24 * 32 && grid.cleared == 0)
}

@Test func oneStampClearsTheCellsNearItsCentre() {
    // A bare veil, so the arithmetic is the web's alone: a stamp multiplies alpha by 1 - .95 (1 - d / brush).
    var grid = HazeGrid(width: 240, height: 320, seed: nil)   // cells are 10 x 10; the brush is 26
    let c = HazeGrid.centre(12, 16, 240, 320)
    grid.press(at: c)
    let centre: Double = 0.93 * 0.05
    let next: Double = 0.93 * (1 - 0.95 * (1 - 10.0 / 26))
    #expect(abs(grid.alpha[16 * 24 + 12] - centre) < 1e-12)
    #expect(abs(grid.alpha[16 * 24 + 13] - next) < 1e-12)
    #expect(grid.alpha[16 * 24 + 15] == 0.93, "30 points away: outside the brush")
    // Cleared below 90/255: within about .35 of the brush (9 pt) of the centre, so only the cell under it; its
    // neighbours 10 pt away keep .386, which is 98.5 of 255.
    let one: Double = 1.0 / 768
    #expect(abs(grid.cleared - one) < 1e-12)
    #expect(grid.stamps == [c])
}

@Test func wipingMostOfThePlateFinishesOnASixthMoveOrOnLift() {
    var grid = HazeGrid(width: 270, height: 360)
    var finishedAt: Int?
    var moves = 0
    // Rows of strokes across the plate, top to bottom, the finger down all the way.
    grid.press(at: Point2(x: 0, y: 0))
    rows: for y in stride(from: 0.0, through: 360, by: 18) {
        for x in stride(from: 0.0, through: 270, by: 27) {
            let p = Point2(x: Int(y / 18) % 2 == 0 ? x : 270 - x, y: y)
            moves += 1
            if grid.move(to: p) {
                finishedAt = moves
                break rows
            }
        }
    }
    #expect(grid.finished && grid.cleared >= HazeGrid.need)
    #expect((finishedAt ?? 1) % 6 == 0, "measured only on every sixth move")
    // A few strokes are not enough.
    var little = HazeGrid(width: 270, height: 360)
    little.press(at: Point2(x: 20, y: 20))
    for x in stride(from: 20.0, through: 250, by: 10) { little.move(to: Point2(x: x, y: 20)) }
    #expect(!little.lift() && little.cleared < HazeGrid.need)
    // Cleared past .55 between measurements: the lift measures it.
    var lifted = HazeGrid(width: 270, height: 360)
    lifted.press(at: Point2(x: 0, y: 0))
    var n = 0
    outer: for y in stride(from: 0.0, through: 360, by: 9) {
        for x in [0.0, 270] {
            lifted.move(to: Point2(x: Int(y / 9) % 2 == 0 ? x : 270 - x, y: y))
            n += 1
            if lifted.cleared >= HazeGrid.need { break outer }
        }
    }
    if !lifted.finished { #expect(lifted.lift() && lifted.finished, "the lift measures what the moves did not") }
    #expect(n > 0)
}

@Test func theSameSeedGivesTheSameHaze() {
    #expect(HazeGrid(width: 300, height: 400, seed: 3) == HazeGrid(width: 300, height: 400, seed: 3))
    #expect(HazeGrid(width: 300, height: 400, seed: 3).clouds != HazeGrid(width: 300, height: 400, seed: 4).clouds)
    // The clouds only thicken the veil (source-over): never under .93, never opaque.
    let grid = HazeGrid(width: 300, height: 400, seed: 3)
    let low: Double = 0.93 - 1e-12
    #expect(grid.alpha.allSatisfy { (a: Double) -> Bool in a >= low && a < 1 })
    #expect(grid.alpha.contains { (a: Double) -> Bool in a > 0.94 })
}
