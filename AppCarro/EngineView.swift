import SwiftUI
import UIKit
import AVFoundation
import SceneKit
import CarroCore

/// Lugar do motor animado (v2). Se o bundle tiver `motor-<id>.mp4`, toca-o em loop à velocidade das rotações;
/// `chamas-<id>.mp4` aparece por cima ao levantar o pé. Sem vídeo, mostra um conta-rotações.
struct EngineView: View {
    let engine: EngineSpec
    let rpm: Double
    let lifted: Bool

    /// O vídeo do Flow representa o motor a estas rotações (velocidade 1×).
    static let videoRPM = 2000.0

    var body: some View {
        if let motor = Bundle.main.url(forResource: "motor-\(engine.id)", withExtension: "mp4") {
            ZStack {
                LoopingVideo(url: motor, rate: videoRate)
                    .id(motor)
                if let flames = Bundle.main.url(forResource: "chamas-\(engine.id)", withExtension: "mp4") {
                    LoopingVideo(url: flames, rate: 1)
                        .id(flames)
                        .blendMode(.screen)
                        .opacity(lifted ? 1 : 0)
                        .animation(.easeOut(duration: 0.15), value: lifted)
                }
            }
        } else if let modelo = Bundle.main.url(forResource: "motor-3d", withExtension: "usdz") {
            ZStack(alignment: .bottom) {
                Motor3D(url: modelo, speed: videoRate)
                Text("\(Int(rpm)) rpm")
                    .font(.title2.monospacedDigit().bold())
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 8)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Motor em 3D a \(Int(rpm)) rpm")
        } else {
            Tachometer(rpm: rpm, redline: engine.redlineRPM)
        }
    }

    /// Proporcional às rotações, entre 0,25× e 3×; parado com o motor desligado.
    private var videoRate: Double {
        rpm < 300 ? 0 : min(max(rpm / Self.videoRPM, 0.25), 3)
    }
}

/// Motor em 3D (USDZ com as peças animadas): a animação anda à velocidade das rotações e roda-se com o dedo.
struct Motor3D: UIViewRepresentable {
    let url: URL
    let speed: Double

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.scene = try? SCNScene(url: url)
        view.autoenablesDefaultLighting = true
        view.allowsCameraControl = true
        view.backgroundColor = .clear
        view.rendersContinuously = true
        view.scene?.rootNode.enumerateHierarchy { node, _ in
            for key in node.animationKeys {
                guard let player = node.animationPlayer(forKey: key) else { continue }
                player.animation.repeatCount = .greatestFiniteMagnitude
                player.play()
            }
        }
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        let target = CGFloat(speed)
        view.scene?.rootNode.enumerateHierarchy { node, _ in
            for key in node.animationKeys {
                guard let player = node.animationPlayer(forKey: key), abs(player.speed - target) > 0.02 else { continue }
                player.speed = target
            }
        }
    }
}

/// Vídeo em loop, sem som, com velocidade de reprodução variável.
struct LoopingVideo: UIViewRepresentable {
    let url: URL
    let rate: Double

    func makeUIView(context: Context) -> PlayerView {
        let view = PlayerView()
        let player = AVQueuePlayer()
        player.isMuted = true
        view.looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        player.rate = Float(rate)
        return view
    }

    func updateUIView(_ view: PlayerView, context: Context) {
        guard let player = view.playerLayer.player else { return }
        var target = Float(rate)
        if target > 2, player.currentItem?.canPlayFastForward == false { target = 2 }
        if abs(player.rate - target) > 0.02 { player.rate = target }
    }
}

final class PlayerView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    var looper: AVPlayerLooper?
}

/// Conta-rotações desenhado, enquanto não há vídeo do motor.
struct Tachometer: View {
    let rpm: Double
    let redline: Double

    var body: some View {
        let maxRPM = (redline / 1000).rounded(.up) * 1000 + 1000
        let fraction = min(max(rpm / maxRPM, 0), 1)
        let redStart = redline / maxRPM
        ZStack {
            arc(from: 0, to: 1, color: Color.white.opacity(0.15))
            arc(from: redStart, to: 1, color: Color.red.opacity(0.8))
            arc(from: 0, to: fraction, color: Color.orange)
            Capsule()
                .fill(Color.white)
                .frame(width: 5, height: 80)
                .offset(y: -40)
                .rotationEffect(.degrees(-135 + 270 * fraction))
            Circle().fill(Color.white).frame(width: 16, height: 16)
            Text("0 – \(Int(maxRPM)) rpm")
                .font(.caption)
                .foregroundStyle(.secondary)
                .offset(y: 60)
        }
        .padding(20)
        .aspectRatio(1, contentMode: .fit)
        .animation(.linear(duration: 0.1), value: rpm)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Conta-rotações: \(Int(rpm)) rpm")
    }

    /// Arco de 270°, de baixo à esquerda a baixo à direita; `from` e `to` de 0 a 1.
    private func arc(from start: Double, to end: Double, color: Color) -> some View {
        Circle()
            .trim(from: 0.75 * start, to: 0.75 * end)
            .stroke(color, style: StrokeStyle(lineWidth: 18, lineCap: .butt))
            .rotationEffect(.degrees(135))
    }
}
