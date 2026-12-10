// The phone sizes (D grows this into the layout checks of map-look). S0: Metrics as declared in 3.12.

import Testing
@testable import StillburnKit

@Test func metricsSizes() {
    #expect(Metrics.pro == Metrics(width: 402, height: 874, top: 62, bottom: 34))
    #expect(Metrics.se.compact)
    #expect(!Metrics.pro.compact)
    #expect(!Metrics.max.compact)
}

@Test func metricsViewportUnits() {
    #expect(Metrics.pro.vw(10) == 40.2)
    #expect(Metrics.se.clamp(20, vw: 10, 30) == 30)
    #expect(Metrics.pro.clamp(50, vw: 10, 60) == 50)
}
