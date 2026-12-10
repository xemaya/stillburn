// Opening the eyes against opening.js (E; architecture.md 9.6): a touch opens the nearest unopened eye within 64 pt;
// ios/tools/vectors/eyes.json holds the web's radius and zoom.

import Foundation
import Testing
@testable import StillburnKit
import StillburnRules

private struct EyesFile: Decodable { let within: Double; let zoom: Double }

@Test func eyesOpenTheNearestWithin64() throws {
    let web = try Vectors.load("eyes.json", as: EyesFile.self)
    #expect(EyesModel.within == web.within && EyesModel.zoom == web.zoom)
    var eyes = EyesModel(points: [Point2(x: 100, y: 200), Point2(x: 180, y: 200)])
    #expect(eyes.tap(Point2(x: 140, y: 300)) == nil, "108 pt from either")
    #expect(eyes.tap(Point2(x: 150, y: 200)) == 1, "nearer the second")
    #expect(eyes.tap(Point2(x: 178, y: 202)) == nil, "the second is open; the first is 78 pt away")
    #expect(!eyes.done)
    #expect(eyes.tap(Point2(x: 130, y: 210)) == 0)
    #expect(eyes.done && eyes.opened == [1, 0])
    #expect(eyes.tap(Point2(x: 100, y: 200)) == nil, "nothing left to open")
}

@Test func onATieTheFirstEyeWinsAnd64Counts() {
    var tie = EyesModel(points: [Point2(x: 100, y: 0), Point2(x: 200, y: 0)])
    #expect(tie.tap(Point2(x: 150, y: 0)) == 0)
    var edge = EyesModel(points: [Point2(x: 100, y: 0)])
    #expect(edge.tap(Point2(x: 164.0001, y: 0)) == nil)
    #expect(edge.tap(Point2(x: 164, y: 0)) == 0)
    // Assistive technology opens an eye by itself.
    var a11y = EyesModel(points: [Point2(x: 0, y: 0), Point2(x: 10, y: 0)])
    #expect(a11y.open(1) && !a11y.open(1) && !a11y.open(5))
    #expect(a11y.tap(Point2(x: 10, y: 0)) == 0)
    #expect(a11y.done)
}

@Test func theEyesMoveApartWithTheCloseUp() {
    let zoomed = EyesModel.zoomed([Point2(x: 40, y: 45), Point2(x: 60, y: 45)])
    #expect(abs(zoomed[0].x - 22) < 1e-12 && abs(zoomed[1].x - 78) < 1e-12 && zoomed[0].y == 45)
    #expect(EyesModel.face(of: [Point2(x: 40, y: 40), Point2(x: 60, y: 50)]) == Point2(x: 50, y: 45))
}
