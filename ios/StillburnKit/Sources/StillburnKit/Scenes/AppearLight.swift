// AppearLight (fx.js appearLight, web/js/lights/*): the guardian's light seeping out of its card's engraving.
//
// The web draws it on a canvas, pixel by pixel. Here it is played back: ios/tools/light/render.mjs records each
// guardian's light from the web itself (web/lab/light.html, the dice fixed) as a video with an alpha channel, and
// notes where the card was on the web's 390 x 844 screen and which part of the screen the video covers. The video is
// laid over this card scaled so the two cards match, and runs from the `.appear` post on the plate's item. Live it
// plays; a snapshot draws the frame at its moment. Reduce Motion: the light is left out (the card still comes up).
//
// Resources: Plates/light/<guardian>.mov and .json.

import SwiftUI
import AVFoundation
import StillburnRules
import StillburnFlow

struct AppearLight: View {
    let stage: Stage
    let item: Item
    let t: StageMS
    let guardian: GuardianKey
    let card: CGSize

    @Environment(\.renderMode) private var mode
    @Environment(\.access) private var access

    var body: some View {
        if !access.reduceMotion, let at = start, let rec = LightRecord.of(guardian) {
            let s = card.width / rec.rect.width
            let frame = CGRect(x: (rec.crop.x - rec.rect.left) * s, y: (rec.crop.y - rec.rect.top) * s,
                               width: rec.crop.width * s, height: rec.crop.height * s)
            let into = max(0, t - at) / 1000
            Group {
                if mode == .snapshot {
                    if let still = rec.frame(at: into) {
                        Image(decorative: still, scale: 1).resizable()
                    }
                } else if into < rec.seconds + 0.5 {
                    LightPlayer(asset: rec.asset, from: into)
                }
            }
            .frame(width: frame.width, height: frame.height)
            .offset(x: frame.minX, y: frame.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    /// When the light was posted on this card, if it has been.
    private var start: StageMS? {
        stage.fx.posted.last { post in
            if case .appear(let i, _) = post.fx { return i == item.id && post.at <= t }
            return false
        }?.at
    }
}

/// One guardian's recorded light: the video and where it sat on the web's screen (render.mjs's json).
struct LightRecord: Decodable {
    struct Box: Decodable { let x: Double; let y: Double; let width: Double; let height: Double }
    struct Rect: Decodable { let left: Double; let top: Double; let width: Double; let height: Double }
    let rect: Rect
    let crop: Box
    let fps: Double
    let frames: Int
    var video: URL = URL(fileURLWithPath: "/")
    /// Opened once and kept, its tracks loading from the first look (fx.js preloadLight), so the light starts on time.
    var asset: AVURLAsset = AVURLAsset(url: URL(fileURLWithPath: "/"))
    var seconds: Double { Double(frames) / fps }

    enum CodingKeys: String, CodingKey { case rect, crop, fps, frames }

    private static var cache: [GuardianKey: LightRecord] = [:]

    static func of(_ g: GuardianKey) -> LightRecord? {
        if let r = cache[g] { return r }
        guard let json = Bundle.module.url(forResource: g.rawValue, withExtension: "json", subdirectory: "Plates/light"),
              let video = Bundle.module.url(forResource: g.rawValue, withExtension: "mov", subdirectory: "Plates/light"),
              let data = try? Data(contentsOf: json),
              var r = try? JSONDecoder().decode(LightRecord.self, from: data) else { return nil }
        r.video = video
        r.asset = AVURLAsset(url: video)
        let asset = r.asset
        Task { _ = try? await asset.load(.tracks, .isPlayable) }
        cache[g] = r
        return r
    }

    /// The frame `seconds` in, for snapshots.
    func frame(at seconds: Double) -> CGImage? {
        let gen = AVAssetImageGenerator(asset: asset)
        gen.requestedTimeToleranceBefore = .zero
        gen.requestedTimeToleranceAfter = .zero
        return try? gen.copyCGImage(at: CMTime(seconds: min(seconds, self.seconds - 1 / fps), preferredTimescale: 600), actualTime: nil)
    }
}

#if canImport(UIKit)
import UIKit

/// The video with its alpha, over whatever is beneath it. Starts `from` seconds in, once; never loops.
private struct LightPlayer: UIViewRepresentable {
    let asset: AVURLAsset
    let from: Double

    func makeUIView(context: Context) -> PlayerView {
        let v = PlayerView()
        v.backgroundColor = .clear
        v.isUserInteractionEnabled = false
        let player = AVPlayer(playerItem: AVPlayerItem(asset: asset))
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resize
        v.playerLayer.backgroundColor = UIColor.clear.cgColor
        if from > 0.05 { player.seek(to: CMTime(seconds: from, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) }
        player.play()
        return v
    }

    func updateUIView(_ v: PlayerView, context: Context) {}

    static func dismantleUIView(_ v: PlayerView, coordinator: ()) {
        v.playerLayer.player?.pause()
        v.playerLayer.player = nil
    }

    final class PlayerView: UIView {
        override static var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
#else
import AppKit

private struct LightPlayer: NSViewRepresentable {
    let asset: AVURLAsset
    let from: Double

    func makeNSView(context: Context) -> NSView {
        let v = NSView()
        v.wantsLayer = true
        let layer = AVPlayerLayer(player: AVPlayer(playerItem: AVPlayerItem(asset: asset)))
        layer.videoGravity = .resize
        layer.backgroundColor = .clear
        v.layer = layer
        layer.player?.isMuted = true
        if from > 0.05 { layer.player?.seek(to: CMTime(seconds: from, preferredTimescale: 600)) }
        layer.player?.play()
        return v
    }

    func updateNSView(_ v: NSView, context: Context) {}
}
#endif
