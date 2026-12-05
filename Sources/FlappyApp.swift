import SwiftUI
import UIKit

@main
struct FlappyApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

struct Pipe {
    var x: CGFloat
    var gapY: CGFloat
    var scored = false
}

final class Game: NSObject, ObservableObject {
    enum Phase { case ready, playing, over }

    var phase: Phase = .ready
    var size: CGSize = .zero
    var birdY: CGFloat = 0
    var vel: CGFloat = 0
    var pipes: [Pipe] = []
    var score = 0
    var best = UserDefaults.standard.integer(forKey: "flappyBest")
    var groundOffset: CGFloat = 0
    var time: CGFloat = 0
    var overTime: CGFloat = 0

    private var link: CADisplayLink?
    private var last: CFTimeInterval = 0
    private var configured = false

    // All sizes scale with screen height so it plays the same on any iPhone.
    var s: CGFloat { max(size.height, 1) / 800 }
    var groundY: CGFloat { size.height - 100 * s }
    var birdX: CGFloat { size.width * 0.3 }
    var radius: CGFloat { 16 * s }
    var pipeW: CGFloat { 70 * s }
    var gap: CGFloat { 185 * s }
    var gravity: CGFloat { 1400 * s }
    var flapSpeed: CGFloat { 440 * s }
    var pipeSpeed: CGFloat { 150 * s }
    var pipeSpacing: CGFloat { 240 * s }

    func start() {
        guard link == nil else { return }
        last = 0
        let l = CADisplayLink(target: self, selector: #selector(step(_:)))
        l.add(to: .main, forMode: .common)
        link = l
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    func reset() {
        phase = .ready
        birdY = groundY * 0.45
        vel = 0
        pipes = []
        score = 0
        overTime = 0
    }

    func tap() {
        switch phase {
        case .ready:
            phase = .playing
            vel = -flapSpeed
        case .playing:
            vel = -flapSpeed
        case .over:
            if overTime > 0.5 { reset() }
        }
    }

    @objc private func step(_ l: CADisplayLink) {
        if last == 0 { last = l.timestamp }
        let dt = CGFloat(min(l.timestamp - last, 1.0 / 30.0))
        last = l.timestamp
        guard size.width > 0 else { return }
        if !configured { reset(); configured = true }
        time += dt

        switch phase {
        case .ready:
            birdY = groundY * 0.45 + sin(time * 5) * 8 * s
            scrollGround(dt)
        case .playing:
            update(dt)
        case .over:
            overTime += dt
            if birdY + radius < groundY {
                vel += gravity * dt
                birdY += vel * dt
                if birdY + radius > groundY { birdY = groundY - radius }
            }
        }
        objectWillChange.send()
    }

    private func scrollGround(_ dt: CGFloat) {
        groundOffset = (groundOffset + pipeSpeed * dt).truncatingRemainder(dividingBy: 24 * s)
    }

    private func update(_ dt: CGFloat) {
        vel += gravity * dt
        birdY += vel * dt
        scrollGround(dt)

        for i in pipes.indices { pipes[i].x -= pipeSpeed * dt }
        pipes.removeAll { $0.x + pipeW < 0 }

        var needPipe = true
        if let lastPipe = pipes.last { needPipe = size.width - lastPipe.x >= pipeSpacing }
        if needPipe {
            let lo = gap / 2 + 60 * s
            let hi = groundY - gap / 2 - 60 * s
            pipes.append(Pipe(x: size.width + 10 * s, gapY: CGFloat.random(in: lo...hi)))
        }

        for i in pipes.indices where !pipes[i].scored && pipes[i].x + pipeW < birdX - radius {
            pipes[i].scored = true
            score += 1
        }

        if birdY < radius { birdY = radius; vel = max(vel, 0) }
        if birdY + radius >= groundY { birdY = groundY - radius; die(); return }

        for p in pipes {
            let top = CGRect(x: p.x, y: -1000, width: pipeW, height: p.gapY - gap / 2 + 1000)
            let botY = p.gapY + gap / 2
            let bottom = CGRect(x: p.x, y: botY, width: pipeW, height: groundY - botY)
            if hits(top) || hits(bottom) { die(); return }
        }
    }

    private func hits(_ r: CGRect) -> Bool {
        let cx = min(max(birdX, r.minX), r.maxX)
        let cy = min(max(birdY, r.minY), r.maxY)
        let dx = birdX - cx, dy = birdY - cy
        let rr = radius * 0.9
        return dx * dx + dy * dy < rr * rr
    }

    private func die() {
        phase = .over
        overTime = 0
        if score > best {
            best = score
            UserDefaults.standard.set(best, forKey: "flappyBest")
        }
        UINotificationFeedbackGenerator().notificationOccurred(.error)
    }
}

struct ContentView: View {
    @StateObject private var game = Game()
    @State private var touching = false

    var body: some View {
        Canvas { ctx, size in
            game.size = size
            draw(&ctx, size)
        }
        .ignoresSafeArea()
        .statusBarHidden(true)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !touching { touching = true; game.tap() }
                }
                .onEnded { _ in touching = false }
        )
        .onAppear { game.start() }
        .onDisappear { game.stop() }
    }

    private func label(_ ctx: inout GraphicsContext, _ text: String, size: CGFloat, at p: CGPoint) {
        let f = Font.system(size: size, weight: .heavy, design: .rounded)
        ctx.draw(Text(text).font(f).foregroundColor(Color.black.opacity(0.35)),
                 at: CGPoint(x: p.x + 2, y: p.y + 3))
        ctx.draw(Text(text).font(f).foregroundColor(Color.white), at: p)
    }

    private func drawPipe(_ ctx: inout GraphicsContext, _ p: Pipe, _ g: Game) {
        let s = g.s, w = g.pipeW, capH = 26 * s, ext = 5 * s
        let topH = p.gapY - g.gap / 2
        let botY = p.gapY + g.gap / 2
        let botH = g.groundY - botY
        let body = Color(red: 0.36, green: 0.74, blue: 0.25)
        let edge = Color(red: 0.17, green: 0.42, blue: 0.13)
        let rects = [
            CGRect(x: p.x, y: -4, width: w, height: topH + 4),
            CGRect(x: p.x - ext, y: topH - capH, width: w + 2 * ext, height: capH),
            CGRect(x: p.x, y: botY, width: w, height: botH),
            CGRect(x: p.x - ext, y: botY, width: w + 2 * ext, height: capH)
        ]
        for r in rects {
            ctx.fill(Path(r), with: .color(body))
            ctx.stroke(Path(r), with: .color(edge), lineWidth: 3 * s)
        }
    }

    private func draw(_ ctx: inout GraphicsContext, _ size: CGSize) {
        let g = game
        let s = g.s

        // Sky
        let sky = Gradient(colors: [Color(red: 0.43, green: 0.78, blue: 0.94),
                                    Color(red: 0.72, green: 0.90, blue: 0.97)])
        ctx.fill(Path(CGRect(origin: .zero, size: size)),
                 with: .linearGradient(sky, startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

        // Clouds (static)
        let clouds: [(CGFloat, CGFloat, CGFloat)] = [(0.18, 0.12, 1.0), (0.72, 0.22, 0.8), (0.42, 0.34, 1.2)]
        for c in clouds {
            let r = CGRect(x: size.width * c.0 - 45 * s * c.2, y: size.height * c.1,
                           width: 90 * s * c.2, height: 30 * s * c.2)
            ctx.fill(Path(ellipseIn: r), with: .color(Color.white.opacity(0.65)))
        }

        // Pipes
        for p in g.pipes { drawPipe(&ctx, p, g) }

        // Ground
        let gy = g.groundY
        ctx.fill(Path(CGRect(x: 0, y: gy, width: size.width, height: size.height - gy)),
                 with: .color(Color(red: 0.87, green: 0.82, blue: 0.58)))
        ctx.fill(Path(CGRect(x: 0, y: gy, width: size.width, height: 14 * s)),
                 with: .color(Color(red: 0.45, green: 0.78, blue: 0.25)))
        var x = -g.groundOffset
        while x < size.width {
            ctx.fill(Path(CGRect(x: x, y: gy, width: 12 * s, height: 14 * s)),
                     with: .color(Color(red: 0.33, green: 0.63, blue: 0.18)))
            x += 24 * s
        }

        // Bird
        let r = g.radius
        var b = ctx
        b.translateBy(x: g.birdX, y: g.birdY)
        var angle = Double(g.vel / (600 * s))
        angle = max(-0.5, min(1.2, angle))
        if g.phase == .ready { angle = 0 }
        b.rotate(by: .radians(angle))
        b.fill(Path(ellipseIn: CGRect(x: -r * 1.15, y: -r, width: r * 2.3, height: r * 2)),
               with: .color(Color(red: 1.0, green: 0.84, blue: 0.2)))
        b.fill(Path(ellipseIn: CGRect(x: -r * 0.9, y: -r * 0.1, width: r * 1.1, height: r * 0.8)),
               with: .color(Color(red: 1.0, green: 0.93, blue: 0.55)))
        b.fill(Path(ellipseIn: CGRect(x: r * 0.15, y: -r * 0.75, width: r * 0.75, height: r * 0.75)),
               with: .color(Color.white))
        b.fill(Path(ellipseIn: CGRect(x: r * 0.45, y: -r * 0.55, width: r * 0.32, height: r * 0.32)),
               with: .color(Color.black))
        var beak = Path()
        beak.move(to: CGPoint(x: r * 0.9, y: -r * 0.2))
        beak.addLine(to: CGPoint(x: r * 1.7, y: r * 0.1))
        beak.addLine(to: CGPoint(x: r * 0.9, y: r * 0.4))
        beak.closeSubpath()
        b.fill(beak, with: .color(Color(red: 1.0, green: 0.47, blue: 0.16)))

        // HUD
        if g.phase != .ready {
            label(&ctx, "\(g.score)", size: 64 * s, at: CGPoint(x: size.width / 2, y: size.height * 0.13))
        }
        if g.phase == .ready {
            label(&ctx, "Tap to flap", size: 36 * s, at: CGPoint(x: size.width / 2, y: size.height * 0.28))
            if g.best > 0 {
                label(&ctx, "Best \(g.best)", size: 24 * s, at: CGPoint(x: size.width / 2, y: size.height * 0.34))
            }
        }
        if g.phase == .over {
            label(&ctx, "Game over", size: 44 * s, at: CGPoint(x: size.width / 2, y: size.height * 0.28))
            label(&ctx, "Score \(g.score)   Best \(g.best)", size: 26 * s, at: CGPoint(x: size.width / 2, y: size.height * 0.35))
            if g.overTime > 0.5 {
                label(&ctx, "Tap to retry", size: 26 * s, at: CGPoint(x: size.width / 2, y: size.height * 0.41))
            }
        }
    }
}
