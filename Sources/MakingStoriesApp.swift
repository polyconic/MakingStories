import AVFoundation
import AppKit
import SwiftUI

@main
struct MakingStoriesApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var delegate

    var body: some Scene {
        Window("MakingStories", id: "main") {
            ContentView()
                .environmentObject(delegate.model)
                .frame(minWidth: 1180, minHeight: 740)
        }
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("Open Video…") { delegate.model.choose() }
                    .keyboardShortcut("o")
            }
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = EditorModel()
    private var scrollMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Read the event into plain values first — NSEvent isn't Sendable, so handing the event
        // itself across the isolation boundary is an error under Swift 6.
        scrollMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            let scroll = ScrollInput(deltaY: event.scrollingDeltaY,
                                     location: event.locationInWindow,
                                     windowNumber: event.windowNumber,
                                     precise: event.hasPreciseScrollingDeltas,
                                     inverted: event.isDirectionInvertedFromDevice,
                                     began: event.phase == .began)
            let handled = MainActor.assumeIsolated { self?.model.scrollZoom(scroll) ?? false }
            return handled ? nil : event
        }
        let args = CommandLine.arguments
        if let i = args.firstIndex(of: "--story-export"), args.count > i + 6 {
            // Letterbox and captions on the default style, centered, for checking the composite.
            var layout = StoryLayout()
            layout.topBar = CGFloat(Double(args[i + 5]) ?? 0)
            layout.bottomBar = CGFloat(Double(args[i + 6]) ?? 0)
            let top = args.count > i + 7 ? args[i + 7] : ""
            let bottom = args.count > i + 8 ? args[i + 8] : ""
            storyHeadless(source: URL(fileURLWithPath: args[i + 1]),
                          output: URL(fileURLWithPath: args[i + 2]),
                          start: Double(args[i + 3]) ?? 0, end: Double(args[i + 4]) ?? 0,
                          layout: layout,
                          overlay: CaptionRenderer.overlay(layout: layout, top: top, bottom: bottom))
            return
        }
        if let i = args.firstIndex(of: "--track-export"), args.count > i + 4 {
            trackHeadless(source: URL(fileURLWithPath: args[i + 1]),
                          output: URL(fileURLWithPath: args[i + 2]),
                          start: Double(args[i + 3]) ?? 0,
                          end: Double(args[i + 4]) ?? 0,
                          near: args.count > i + 6
                              ? CGPoint(x: Double(args[i + 5]) ?? 0.5, y: Double(args[i + 6]) ?? 0.5) : nil)
            return
        }
        if let i = args.firstIndex(of: "--pan-export"), args.count > i + 6 {
            // A known linear pan, for checking the transform ramps without involving detection.
            let (start, end) = (Double(args[i + 3]) ?? 0, Double(args[i + 4]) ?? 0)
            let (x0, x1) = (Double(args[i + 5]) ?? 0.5, Double(args[i + 6]) ?? 0.5)
            let steps = 20
            let points = (0...steps).map { s -> TrackPoint in
                let f = Double(s) / Double(steps)
                return TrackPoint(time: start + (end - start) * f,
                                  subject: CGPoint(x: x0 + (x1 - x0) * f, y: 0.5))
            }
            panHeadless(source: URL(fileURLWithPath: args[i + 1]),
                        output: URL(fileURLWithPath: args[i + 2]),
                        start: start, end: end, pan: points)
            return
        }
        guard let i = args.firstIndex(of: "--export"), args.count > i + 6 else { return }
        headless(source: URL(fileURLWithPath: args[i + 1]),
                 output: URL(fileURLWithPath: args[i + 2]),
                 start: Double(args[i + 3]) ?? 0,
                 end: Double(args[i + 4]) ?? 0,
                 offset: CGPoint(x: Double(args[i + 5]) ?? 0.5, y: Double(args[i + 6]) ?? 0.5),
                 zoom: args.count > i + 7 ? CGFloat(Double(args[i + 7]) ?? 1) : 1)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let url = urls.first { model.load(url) }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }

    /// `MakingStories --story-export <in> <out> <start> <end> <topBar> <bottomBar> [top] [bottom]`
    private func storyHeadless(source: URL, output: URL, start: Double, end: Double,
                               layout: StoryLayout, overlay: CGImage?) {
        Task {
            do {
                let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                        end: CMTime(seconds: end, preferredTimescale: 600))
                try await Exporter.export(source: source, range: range, offset: CGPoint(x: 0.5, y: 0.5),
                                          layout: layout, overlay: overlay, to: output)
                print(output.path)
            } catch {
                print("failed: \(error.localizedDescription)")
            }
            NSApp.terminate(nil)
        }
    }

    private func panHeadless(source: URL, output: URL, start: Double, end: Double,
                             pan: [TrackPoint]) {
        Task {
            do {
                let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                        end: CMTime(seconds: end, preferredTimescale: 600))
                try await Exporter.export(source: source, range: range,
                                          offset: CGPoint(x: 0.5, y: 0.5), pan: pan, to: output)
                print(output.path)
            } catch {
                print("failed: \(error.localizedDescription)")
            }
            NSApp.terminate(nil)
        }
    }

    /// `MakingStories --track-export <in> <out> <start> <end> [nearX nearY]` — track the subject,
    /// or the one nearest a point as a second frame does, then export.
    private func trackHeadless(source: URL, output: URL, start: Double, end: Double, near: CGPoint?) {
        Task {
            do {
                let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                        end: CMTime(seconds: end, preferredTimescale: 600))
                let points = try await Tracker.track(source: source, range: range, near: near) { _ in }
                print("tracked \(points.count) points")
                for p in points.enumerated().filter({ $0.offset % 8 == 0 }).map(\.element) {
                    print(String(format: "  t=%.2f subject=(%.3f, %.3f)", p.time, p.subject.x, p.subject.y))
                }
                try await Exporter.export(source: source, range: range,
                                          offset: CGPoint(x: 0.5, y: 0.5), pan: points, to: output)
                print(output.path)
            } catch {
                print("failed: \(error.localizedDescription)")
            }
            NSApp.terminate(nil)
        }
    }

    /// `MakingStories --export <in> <out> <start> <end> <offsetX> <offsetY> [zoom]` — one clip, no window.
    private func headless(source: URL, output: URL, start: Double, end: Double,
                          offset: CGPoint, zoom: CGFloat) {
        Task {
            do {
                let range = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 600),
                                        end: CMTime(seconds: end, preferredTimescale: 600))
                try await Exporter.export(source: source, range: range, offset: offset,
                                          zoom: zoom, to: output)
                print(output.path)
            } catch {
                print("failed: \(error.localizedDescription)")
            }
            NSApp.terminate(nil)
        }
    }
}
