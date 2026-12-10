import SwiftUI
import Observation
import F
public enum StageTimeSource: Sendable, Equatable { case live, fixed(Double) }
public struct StageTimeKey: EnvironmentKey { public static let defaultValue: StageTimeSource = .live }
public struct Metrics: Equatable, Sendable { public var width, height, top, bottom: Double
    public init(width: Double, height: Double, top: Double, bottom: Double) { self.width = width; self.height = height; self.top = top; self.bottom = bottom }
    public static let pro = Metrics(width: 402, height: 874, top: 62, bottom: 34) }
public struct MetricsKey: EnvironmentKey { public static let defaultValue: Metrics = .pro }
/// The app's own accessibility settings: filled from the system in the live app, set directly in snapshots.
public struct Access: Equatable, Sendable { public var reduceMotion = false; public var increaseContrast = false; public var boldText = false; public init() {} }
public struct AccessKey: EnvironmentKey { public static let defaultValue = Access() }
extension EnvironmentValues {
    public var stageTime: StageTimeSource { get { self[StageTimeKey.self] } set { self[StageTimeKey.self] = newValue } }
    public var metrics: Metrics { get { self[MetricsKey.self] } set { self[MetricsKey.self] = newValue } }
    public var access: Access { get { self[AccessKey.self] } set { self[AccessKey.self] = newValue } }
}
@Observable public final class AppModel {
    public let host: FlowHost
    public init(host: FlowHost) { self.host = host }
    public func onScenePhase(_ p: ScenePhase) { host.scene(p == .active ? .active : p == .inactive ? .inactive : .background) }
}
public struct PillStyle: ButtonStyle { public init() {}
    public func makeBody(configuration: Configuration) -> some View {
        configuration.label.padding(14).overlay(Capsule().stroke(.white.opacity(0.32))).scaleEffect(configuration.isPressed ? 0.97 : 1) } }
public struct Probe: View {
    @Environment(\.stageTime) private var t
    @Environment(\.access) private var access
    @Environment(\.accessibilityReduceMotion) private var sysReduce
    @Environment(\.colorSchemeContrast) private var sysContrast
    @Environment(\.legibilityWeight) private var sysWeight
    public init() {}
    public var body: some View {
        VStack { Text("t \(String(describing: t)) r \(access.reduceMotion) \(sysReduce) c \(String(describing: sysContrast)) w \(String(describing: sysWeight))")
            Button("Keep the mark") {}.buttonStyle(PillStyle()) }
    }
}
/// Roots copy the system's settings into the app's own key (live app only).
public struct AccessBridge<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.legibilityWeight) private var weight
    let content: Content
    public init(@ViewBuilder content: () -> Content) { self.content = content() }
    public var body: some View {
        var a = Access(); a.reduceMotion = reduce; a.increaseContrast = contrast == .increased; a.boldText = weight == .bold
        return content.environment(\.access, a)
    }
}
