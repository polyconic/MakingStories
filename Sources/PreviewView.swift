import AVFoundation
import AppKit
import SwiftUI

final class PlayerNSView: NSView {
    let playerLayer = AVPlayerLayer()

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        playerLayer.videoGravity = .resizeAspect
        layer = CALayer()
        layer?.addSublayer(playerLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        playerLayer.frame = bounds
        CATransaction.commit()
    }
}

struct PlayerView: NSViewRepresentable {
    let player: AVPlayer?
    var onMake: ((NSView) -> Void)?

    func makeNSView(context: Context) -> PlayerNSView {
        let view = PlayerNSView()
        view.playerLayer.player = player
        onMake?(view)
        return view
    }

    func updateNSView(_ view: PlayerNSView, context: Context) {
        if view.playerLayer.player !== player { view.playerLayer.player = player }
    }
}

extension Segment {
    static func color(_ k: Int) -> Color {
        [Color.white, Color.yellow, Color.cyan, Color.pink][k % 4]
    }
}

struct PreviewView: View {
    @EnvironmentObject var model: EditorModel

    var body: some View {
        GeometryReader { geo in
            let video = CropMath.videoRect(container: geo.size, content: model.displaySize)
            let scale = model.displaySize.width > 0 ? video.width / model.displaySize.width : 1
            let clip = model.currentSegment
            let crops = clip.frames.map { frame in
                let source = CropMath.cropRect(source: model.displaySize, aspect: model.aspect,
                                               offset: frame.offset(at: model.currentTime,
                                                                    source: model.displaySize,
                                                                    aspect: model.aspect),
                                               zoom: frame.zoom)
                return CGRect(x: video.minX + source.minX * scale, y: video.minY + source.minY * scale,
                              width: source.width * scale, height: source.height * scale)
            }
            let slacks = crops.map { CGSize(width: video.width - $0.width, height: video.height - $0.height) }
            let several = crops.count > 1

            ZStack {
                PlayerView(player: model.player) { model.previewView = $0 }
                Path(CGPath(rect: video, transform: nil)
                    .subtracting(crops.reduce(CGMutablePath()) { path, rect in
                        path.addRect(rect)
                        return path
                    }))
                    .fill(Color.black.opacity(0.6))
                    .allowsHitTesting(false)
                // The frame being edited is drawn last so it sits on top where frames overlap.
                ForEach(order(crops.count, selected: clip.active), id: \.self) { k in
                    let crop = crops[k]
                    let editing = k == clip.active
                    Rectangle()
                        .strokeBorder(Segment.color(k).opacity(editing || !several ? 1 : 0.55),
                                      lineWidth: editing ? 2 : 1.5)
                        .frame(width: crop.width, height: crop.height)
                        .overlay(alignment: .topLeading) {
                            if several {
                                Text(Segment.letter(k))
                                    .font(.caption.bold())
                                    .foregroundStyle(Color.black)
                                    .padding(.horizontal, 5)
                                    .background(Segment.color(k).opacity(editing ? 1 : 0.55))
                            }
                        }
                        .position(x: crop.midX, y: crop.midY)
                        .shadow(color: .black.opacity(0.5), radius: 3)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        model.dragCrop(by: value.translation, slacks: slacks,
                                       hit: hit(value.startLocation, crops: crops, selected: clip.active))
                    }
                    .onEnded { _ in model.endCropDrag() }
            )
        }
        .background(Color.black)
    }

    private func order(_ count: Int, selected: Int) -> [Int] {
        (0..<count).filter { $0 != selected } + [selected]
    }

    /// The frame being edited wins where frames overlap; a drag outside every frame moves it too.
    private func hit(_ point: CGPoint, crops: [CGRect], selected: Int) -> Int? {
        if crops.indices.contains(selected), crops[selected].contains(point) { return selected }
        return crops.indices.last { crops[$0].contains(point) }
    }
}
