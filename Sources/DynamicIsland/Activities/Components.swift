import SwiftUI

struct ArtworkView: View {
    let image: NSImage?
    let size: CGFloat
    let radius: CGFloat

    var body: some View {
        ZStack {
            if let image {
                Image(nsImage: image)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
                    .transition(.opacity)
            } else {
                Color(white: 0.17)
                Symbol(name: "music.note", size: size * 0.42, weight: .medium)
                    .foregroundStyle(.white.opacity(0.4))
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        // Keeps dark covers from melting into the black island.
        .overlay {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5)
        }
        .animation(.easeInOut(duration: 0.3), value: image)
    }
}

private struct SavesPowerKey: EnvironmentKey {
    static let defaultValue = false
}

private struct ReducesMotionKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Low Power Mode is on: endless animations run at a lower frame rate.
    var savesPower: Bool {
        get { self[SavesPowerKey.self] }
        set { self[SavesPowerKey.self] = newValue }
    }

    /// Reduce Motion is on and the island is set to follow it.
    var reducesMotion: Bool {
        get { self[ReducesMotionKey.self] }
        set { self[ReducesMotionKey.self] = newValue }
    }
}

/// Waveform bars in the artwork's accent colour. Animated with Core Animation
/// keyframes so they cost no CPU in the app while music plays.
struct WaveformView: NSViewRepresentable {
    let color: Color
    let isPlaying: Bool
    var bars = 4
    @Environment(\.savesPower) private var savesPower
    @Environment(\.reducesMotion) private var reducesMotion

    func makeNSView(context: Context) -> WaveformLayerView {
        WaveformLayerView(bars: bars)
    }

    func updateNSView(_ view: WaveformLayerView, context: Context) {
        let mode: WaveformLayerView.Mode = !isPlaying ? .resting
            : reducesMotion ? .still
            : .moving(framesPerSecond: savesPower ? 15 : 30)
        view.update(color: NSColor(color), mode: mode)
    }
}

final class WaveformLayerView: NSView {
    enum Mode: Equatable {
        case resting  // Paused: a row of dots.
        case still    // Playing, without the movement.
        /// Bars this small look fluid at 30, so a 120 Hz display needn't run at full
        /// speed for them. (Makes no difference on a 60 Hz display.)
        case moving(framesPerSecond: Float)

        var isMoving: Bool {
            if case .moving = self { return true }
            return false
        }
    }

    private static let envelope: [CGFloat] = [0.6, 0.95, 0.8, 1.0, 0.65]
    private var barLayers: [CALayer] = []
    private var mode = Mode.resting

    init(bars: Int) {
        super.init(frame: .zero)
        wantsLayer = true
        for _ in 0..<bars {
            let bar = CALayer()
            bar.backgroundColor = NSColor.white.cgColor
            layer?.addSublayer(bar)
            barLayers.append(bar)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    private var barWidth: CGFloat {
        bounds.width / (CGFloat(barLayers.count) * 1.7 - 0.7)
    }

    private var restScale: CGFloat {
        bounds.height > 0 ? min(1, barWidth / bounds.height) : 1
    }

    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let width = barWidth
        for (index, bar) in barLayers.enumerated() {
            bar.bounds = CGRect(x: 0, y: 0, width: width, height: bounds.height)
            bar.position = CGPoint(x: CGFloat(index) * width * 1.7 + width / 2, y: bounds.midY)
            bar.cornerRadius = width / 2
            if !mode.isMoving { bar.transform = stillTransform(index, in: mode) }
        }
        CATransaction.commit()
        startWaveIfNeeded()
    }

    private func stillTransform(_ index: Int, in mode: Mode) -> CATransform3D {
        let height = mode == .still ? Self.envelope[index % Self.envelope.count] * 0.8 : restScale
        return CATransform3DMakeScale(1, height, 1)
    }

    func update(color: NSColor, mode: Mode) {
        let cgColor = color.cgColor
        for bar in barLayers where bar.backgroundColor != cgColor {
            bar.backgroundColor = cgColor
        }
        guard mode != self.mode else { return }
        self.mode = mode
        stopWave(settlingInto: mode)
        startWaveIfNeeded()
    }

    private func startWaveIfNeeded() {
        guard case .moving(let framesPerSecond) = mode, bounds.height > 0 else { return }
        for (index, bar) in barLayers.enumerated() where bar.animation(forKey: "wave") == nil {
            let envelope = Self.envelope[index % Self.envelope.count]
            var values = (0..<9).map { _ in 0.22 + 0.78 * CGFloat.random(in: 0.12...1) * envelope }
            values.append(values[0])  // Loop seamlessly.

            let wave = CAKeyframeAnimation(keyPath: "transform.scale.y")
            wave.values = values
            wave.duration = Double.random(in: 1.5...2.1)
            wave.calculationMode = .cubic
            wave.repeatCount = .infinity
            wave.timeOffset = Double.random(in: 0...wave.duration)
            wave.isRemovedOnCompletion = false
            wave.preferredFrameRateRange = CAFrameRateRange(
                minimum: framesPerSecond / 2, maximum: framesPerSecond, preferred: framesPerSecond
            )
            bar.transform = CATransform3DIdentity
            bar.add(wave, forKey: "wave")
        }
    }

    private func stopWave(settlingInto next: Mode) {
        for (index, bar) in barLayers.enumerated() {
            if let current = bar.presentation()?.transform { bar.transform = current }
            bar.removeAnimation(forKey: "wave")
            if !next.isMoving { bar.transform = stillTransform(index, in: next) }
        }
    }
}

/// Scrolls text that doesn't fit. The text is drawn once and moved by Core
/// Animation, so a long title costs nothing per frame.
struct MarqueeText: NSViewRepresentable {
    let text: String
    let size: CGFloat
    let weight: NSFont.Weight
    let color: NSColor
    let height: CGFloat

    func makeNSView(context: Context) -> MarqueeView {
        MarqueeView()
    }

    func updateNSView(_ view: MarqueeView, context: Context) {
        view.configure(text: text, font: .systemFont(ofSize: size, weight: weight), color: color, gap: size * 2.4, speed: size * 2)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: MarqueeView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? nsView.textSize.width, height: height)
    }
}

final class MarqueeView: NSView {
    private(set) var textSize = CGSize.zero

    private let strip = CALayer()  // Holds both copies of the text; this is what scrolls.
    private let first = CALayer()
    private let second = CALayer()
    private let fade = CAGradientLayer()
    private var text = ""
    private var font = NSFont.systemFont(ofSize: 13)
    private var color = NSColor.white
    private var gap: CGFloat = 30
    private var speed: CGFloat = 26
    private var scrollSignature: [CGFloat] = []

    override init(frame: NSRect) {
        super.init(frame: frame)
        wantsLayer = true
        layer?.masksToBounds = true
        let still = ["position": NSNull(), "bounds": NSNull(), "contents": NSNull(), "hidden": NSNull()]
        for sublayer in [strip, first, second] { sublayer.actions = still }
        strip.addSublayer(first)
        strip.addSublayer(second)
        layer?.addSublayer(strip)
        fade.startPoint = CGPoint(x: 0, y: 0.5)
        fade.endPoint = CGPoint(x: 1, y: 0.5)
        fade.colors = [NSColor.clear, .black, .black, .clear].map(\.cgColor)
        fade.locations = [0, 0.04, 0.92, 1]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    func configure(text: String, font: NSFont, color: NSColor, gap: CGFloat, speed: CGFloat) {
        guard text != self.text || font != self.font || color != self.color else { return }
        self.text = text
        self.font = font
        self.color = color
        self.gap = gap
        self.speed = speed
        render()
        needsLayout = true
    }

    override func viewDidChangeBackingProperties() {
        super.viewDidChangeBackingProperties()
        render()
    }

    private func render() {
        let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
        let measured = attributed.size()
        textSize = CGSize(width: ceil(measured.width), height: ceil(measured.height))
        guard textSize.width > 0 else {
            first.contents = nil
            second.contents = nil
            return
        }
        let scale = window?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2
        let image = NSImage(size: textSize, flipped: false) { _ in
            attributed.draw(at: .zero)
            return true
        }
        let contents = image.layerContents(forContentsScale: scale)
        for copy in [first, second] {
            copy.contents = contents
            copy.contentsScale = scale
        }
    }

    override func layout() {
        super.layout()
        let y = ((bounds.height - textSize.height) / 2).rounded()
        first.frame = CGRect(x: 0, y: y, width: textSize.width, height: textSize.height)
        second.frame = CGRect(x: textSize.width + gap, y: y, width: textSize.width, height: textSize.height)
        strip.frame = CGRect(x: 0, y: 0, width: textSize.width * 2 + gap, height: bounds.height)
        fade.frame = bounds

        let overflow = textSize.width > bounds.width + 0.5
        second.isHidden = !overflow
        layer?.mask = overflow ? fade : nil

        let signature = [textSize.width, bounds.width, gap, speed]
        guard signature != scrollSignature else { return }
        scrollSignature = signature
        strip.removeAnimation(forKey: "scroll")
        guard overflow else { return }

        let distance = textSize.width + gap
        let pause = 2.2
        let travel = Double(distance / speed)
        let scroll = CAKeyframeAnimation(keyPath: "transform.translation.x")
        scroll.values = [0, 0, -distance]
        scroll.keyTimes = [0, NSNumber(value: pause / (pause + travel)), 1]
        scroll.duration = pause + travel
        scroll.repeatCount = .infinity
        scroll.isRemovedOnCompletion = false
        scroll.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 60, preferred: 60)
        strip.add(scroll, forKey: "scroll")
    }
}

/// Like `.periodic`, but draws only once while there is nothing to follow (paused).
struct TickSchedule: TimelineSchedule {
    let interval: TimeInterval
    let isRunning: Bool
    /// Ticks land a whole number of intervals away from this moment.
    var anchor: Date?

    func entries(from start: Date, mode: TimelineScheduleMode) -> AnyIterator<Date> {
        var next: Date? = start
        var isFirst = true
        return AnyIterator {
            guard let current = next else { return nil }
            var step = interval
            if isFirst, let anchor {
                let phase = anchor.timeIntervalSince(current).truncatingRemainder(dividingBy: interval)
                step = phase > 0 ? phase : phase + interval
            }
            isFirst = false
            next = isRunning ? current.addingTimeInterval(step) : nil
            return current
        }
    }
}

struct ProgressRow: View {
    let elapsed: Double
    let duration: Double
    let onSeek: (Double) -> Void

    @Environment(\.ui) private var ui
    @State private var dragFraction: Double?
    @State private var hovering = false

    var body: some View {
        let live = duration <= 0
        let fraction = dragFraction ?? (live ? 0 : min(max(elapsed / duration, 0), 1))
        let active = dragFraction != nil || hovering

        HStack(spacing: ui(10)) {
            Text(live ? "" : Self.format(fraction * duration))
                .frame(width: ui(38), alignment: .leading)

            GeometryReader { geo in
                let width = geo.size.width
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.white.opacity(0.2))
                    Capsule()
                        .fill(Color.white.opacity(active ? 1 : 0.9))
                        .frame(width: max(0, width * fraction))
                }
                .frame(height: active ? ui(8) : ui(5))
                .frame(maxHeight: .infinity)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard !live, width > 0 else { return }
                            dragFraction = min(max(value.location.x / width, 0), 1)
                        }
                        .onEnded { value in
                            guard !live, width > 0 else { return }
                            let target = min(max(value.location.x / width, 0), 1)
                            onSeek(target * duration)
                            dragFraction = nil
                        }
                )
                .onHover { hovering = $0 }
                .animation(.spring(duration: 0.25, bounce: 0.2), value: active)
            }

            Text(live ? "LIVE" : "-" + Self.format(max(0, duration - fraction * duration)))
                .frame(width: ui(42), alignment: .trailing)
        }
        .font(.system(size: ui(10.5), weight: .medium).monospacedDigit())
        .foregroundStyle(Color.white.opacity(0.5))
    }

    static func format(_ seconds: Double) -> String {
        let total = Int(seconds.rounded(.down))
        let h = total / 3600, m = (total % 3600) / 60, s = total % 60
        return h > 0 ? String(format: "%d:%02d:%02d", h, m, s) : String(format: "%d:%02d", m, s)
    }
}

/// SF Symbol drawn through AppKit. SwiftUI's symbol views pull in the symbol
/// animation engine (~60 MB) as soon as a symbol changes, so icons that swap use this.
struct Symbol: View {
    let name: String
    let size: CGFloat
    var weight: NSFont.Weight = .semibold
    /// Lights up part of the symbol, like the waves of a speaker (0…1).
    var level: Double?

    @MainActor private static var cache: [String: NSImage] = [:]

    var body: some View {
        Image(nsImage: Self.image(name, size, weight, level))
            .renderingMode(.template)
    }

    @MainActor private static func image(_ name: String, _ size: CGFloat, _ weight: NSFont.Weight, _ level: Double?) -> NSImage {
        let key = "\(name)|\(size)|\(weight.rawValue)|\(level ?? -1)"
        if let cached = cache[key] { return cached }
        let configuration = NSImage.SymbolConfiguration(pointSize: size, weight: weight)
        let symbol = level.map { NSImage(systemSymbolName: name, variableValue: $0, accessibilityDescription: nil) }
            ?? NSImage(systemSymbolName: name, accessibilityDescription: nil)
        let image = symbol?.withSymbolConfiguration(configuration) ?? NSImage()
        image.isTemplate = true
        cache[key] = image
        return image
    }
}

/// Changes symbol like the system's controls do: one shrinks away as the other grows in.
struct SwapSymbol: View {
    let name: String
    let size: CGFloat
    var weight: NSFont.Weight = .semibold

    var body: some View {
        ZStack {
            Symbol(name: name, size: size, weight: weight)
                .id(name)
                .transition(.scale(scale: 0.4).combined(with: .opacity))
        }
        .animation(.spring(duration: 0.3, bounce: 0.25), value: name)
    }
}

/// Content settles into focus just behind the island as it opens, row after row. It
/// waits for whatever was there before to clear.
struct Reveal: ViewModifier {
    var order = 0
    @State private var shown = false
    @Environment(\.ui) private var ui
    @Environment(\.reducesMotion) private var reducesMotion

    func body(content: Content) -> some View {
        let settled = shown || reducesMotion
        content
            .blur(radius: settled ? 0 : ui(5))
            .offset(y: settled ? 0 : -ui(8))
            .opacity(shown ? 1 : 0)
            .onAppear {
                withAnimation(.smooth(duration: 0.38).delay(0.09 + 0.04 * Double(order))) { shown = true }
            }
    }
}

/// Appears with a small bounce, for the detail that confirms something.
struct PopIn: ViewModifier {
    var delay: Double = 0.18
    @State private var shown = false
    @Environment(\.reducesMotion) private var reducesMotion

    func body(content: Content) -> some View {
        content
            .scaleEffect(shown || reducesMotion ? 1 : 0.3)
            .opacity(shown ? 1 : 0)
            .onAppear {
                withAnimation(.spring(duration: 0.42, bounce: 0.42).delay(delay)) { shown = true }
            }
    }
}

struct ControlButton: View {
    let symbol: String
    let size: CGFloat
    /// Skip buttons lean in their direction when pressed.
    var lean: CGFloat = 0
    let action: () -> Void
    @State private var hovering = false
    @State private var offset: CGFloat = 0

    var body: some View {
        Button {
            action()
            guard lean != 0 else { return }
            withAnimation(.easeOut(duration: 0.1)) {
                offset = lean
            } completion: {
                withAnimation(.spring(duration: 0.4, bounce: 0.45)) { offset = 0 }
            }
        } label: {
            SwapSymbol(name: symbol, size: size)
                .offset(x: offset)
                .foregroundStyle(.white)
                .frame(width: size * 1.9, height: size * 1.9)
                .background(Circle().fill(Color.white.opacity(hovering ? 0.12 : 0)))
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

struct CircleButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder let label: () -> Label
    @Environment(\.ui) private var ui
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            label()
                .foregroundStyle(.white)
                .frame(width: ui(32), height: ui(32))
                .background(Circle().fill(.white.opacity(hovering ? 0.26 : 0.18)))
                .contentShape(Circle())
        }
        .buttonStyle(PressScaleStyle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

/// A round timer preset, like the ones in the Timers app.
struct PresetButton: View {
    let minutes: Int
    let action: () -> Void
    @Environment(\.ui) private var ui
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Text("\(minutes)")
                .font(.system(size: ui(13), weight: .semibold).monospacedDigit())
                .foregroundStyle(Color.timerOrange)
                .frame(width: ui(30), height: ui(30))
                .background(Circle().fill(Color.timerOrange.opacity(hovering ? 0.32 : 0.2)))
                .contentShape(Circle())
        }
        .accessibilityLabel("Start a \(minutes) minute timer")
        .buttonStyle(PressScaleStyle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

struct PressScaleStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.86 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.spring(duration: 0.22, bounce: 0.4), value: configuration.isPressed)
    }
}

struct BatteryGlyph: View {
    let level: Int
    let tint: Color
    var showsBolt = false
    /// Fills up from empty when it appears.
    var fillsIn = false
    @State private var filled = false
    @Environment(\.ui) private var ui

    var body: some View {
        let width = ui(25), height = ui(12.5), inset = ui(2)
        let shown = fillsIn && !filled ? 0 : min(max(level, 0), 100)
        HStack(spacing: ui(1.5)) {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: ui(4), style: .continuous)
                    .stroke(Color.white.opacity(0.38), lineWidth: ui(1.1))
                RoundedRectangle(cornerRadius: ui(2.4), style: .continuous)
                    .fill(tint)
                    .frame(width: max(ui(2), (width - inset * 2) * CGFloat(shown) / 100))
                    .padding(inset)
            }
            .frame(width: width, height: height)
            .overlay {
                if showsBolt {
                    Image(systemName: "bolt.fill")
                        .font(.system(size: ui(8.5), weight: .heavy))
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.4), radius: ui(1))
                }
            }
            Capsule()
                .fill(Color.white.opacity(0.38))
                .frame(width: ui(1.8), height: ui(4.5))
        }
        .onAppear {
            guard fillsIn else { return }
            withAnimation(.smooth(duration: 0.8).delay(0.2)) { filled = true }
        }
    }
}
