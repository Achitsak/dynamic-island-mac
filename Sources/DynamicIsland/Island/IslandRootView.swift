import SwiftUI

struct IslandRootView: View {
    let model: IslandModel
    @Environment(\.accessibilityReduceMotion) private var systemReducesMotion
    private var reducesMotion: Bool { systemReducesMotion && model.settings.followReduceMotion }

    /// Width and height move on separate springs, which is what makes the island feel
    /// liquid: it reaches out sideways first and then drops; closing, it lifts first.
    private func springs(for p: Presentation) -> (width: Animation, height: Animation) {
        if reducesMotion { return (.smooth(duration: 0.25), .smooth(duration: 0.25)) }
        switch p {
        case .expanded:
            return (.spring(duration: 0.4, bounce: 0.2), .spring(duration: 0.48, bounce: 0.24))
        case .hud(let hud) where hud.isBanner:
            return (.spring(duration: 0.4, bounce: 0.22), .spring(duration: 0.48, bounce: 0.28))
        default:
            return (.spring(duration: 0.42, bounce: 0.14), .spring(duration: 0.34, bounce: 0.06))
        }
    }

    var body: some View {
        let p = model.presentation
        let size = model.size(for: p)
        let radii = model.cornerRadii(for: p)
        let shape = IslandShape(topRadius: radii.top, bottomRadius: radii.bottom)
        let ui = UIScale(unit: model.geometry.unit)
        let springs = springs(for: p)

        ZStack(alignment: .top) {
            content(for: p)
        }
        .frame(width: size.width, alignment: .top)
        .animation(springs.width, value: model.layoutKey)
        .frame(height: size.height, alignment: .top)
        .overlay(alignment: .topLeading) {
            if let spot = model.artworkSpot(for: p) {
                HeroArtwork(nowPlaying: model.nowPlaying, spot: spot, isExpanded: p == .expanded)
                    .transition(.hero)
            }
        }
        .overlay(alignment: .topTrailing) {
            if let spot = model.waveformSpot(for: p) {
                HeroWaveform(nowPlaying: model.nowPlaying, spot: spot)
                    .transition(.hero)
            }
        }
        .background(shape.fill(Color.black))
        .clipShape(shape)
        .contentShape(shape)
        .onTapGesture { model.handleTap() }
        .contextMenu { contextMenu }
        .opacity(p == .idle && model.hidesWhenIdle ? 0 : 1)
        .animation(springs.height, value: model.layoutKey)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .ignoresSafeArea()
        .environment(\.ui, ui)
        .environment(\.savesPower, model.battery.isLowPowerMode)
        .environment(\.reducesMotion, reducesMotion)
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private func content(for p: Presentation) -> some View {
        let size = model.contentSize(for: p)
        switch p {
        case .idle, .compact(.music):
            Color.clear  // Music is just the cover and the waveform; see `HeroSpot`.
        case .compact(.timer):
            CompactTimerView(timer: model.timer, leavesRoomForArtwork: false, notchGap: model.geometry.earGap)
                .frame(width: size.width, height: size.height)
                .transition(.islandContent)
        case .compact(.musicAndTimer):
            CompactTimerView(timer: model.timer, leavesRoomForArtwork: true, notchGap: model.geometry.earGap)
                .frame(width: size.width, height: size.height)
                .transition(.islandContent)
        case .compact(.charging):
            CompactChargingView(battery: model.battery, notchGap: model.geometry.earGap)
                .frame(width: size.width, height: size.height)
                .transition(.islandContent)
        case .hud(let hud):
            HUDView(hud: hud, model: model)
                .frame(width: size.width, height: size.height)
                .id(hud.kind)
                .transition(.islandContent)
        case .expanded:
            ExpandedView(model: model)
                .frame(width: size.width, height: size.height, alignment: .top)
                .transition(.islandExpandedContent)
        }
    }

    @ViewBuilder
    private var contextMenu: some View {
        Button("Settings…") { NotificationCenter.default.post(name: .openIslandSettings, object: nil) }
        Divider()
        Button("Quit Dynamic Island") { NSApp.terminate(nil) }
    }
}

// MARK: - Content transition

/// No scaling here on purpose: the shape already moves, and scaling the content
/// as well looks wobbly.
private struct SoftFocus: ViewModifier {
    var blur: CGFloat
    var opacity: Double

    func body(content: Content) -> some View {
        content
            .blur(radius: blur)
            .opacity(opacity)
    }
}

extension AnyTransition {
    /// Only for appearing and leaving; between spots the cover and waveform move.
    static var hero: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.22).delay(0.06)),
            removal: .opacity.animation(.easeOut(duration: 0.08))
        )
    }

    /// One text dissolving into another.
    static var softSwap: AnyTransition {
        .modifier(active: SoftFocus(blur: 6, opacity: 0), identity: SoftFocus(blur: 0, opacity: 1))
    }

    static var islandContent: AnyTransition {
        .asymmetric(
            insertion: .modifier(
                active: SoftFocus(blur: 6, opacity: 0),
                identity: SoftFocus(blur: 0, opacity: 1)
            )
            .animation(.easeOut(duration: 0.26).delay(0.06)),
            removal: .opacity.animation(.easeOut(duration: 0.08))
        )
    }

    /// Blurring the whole expanded panel is expensive, so it only fades; its rows
    /// come into focus one by one.
    static var islandExpandedContent: AnyTransition {
        .asymmetric(
            insertion: .opacity.animation(.easeOut(duration: 0.18)),
            removal: .opacity.animation(.easeOut(duration: 0.08))
        )
    }
}
