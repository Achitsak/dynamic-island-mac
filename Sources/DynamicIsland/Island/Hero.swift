import SwiftUI

/// The cover and the waveform exist once, above the rest of the content, and travel
/// between the spots below; the views underneath only leave room for them. Drawing
/// them in every view and cross-fading would show two covers of different sizes.
struct HeroSpot: Equatable {
    /// Distance from the island's side and top edges. Measured from the edge, so the
    /// picture stays inside while the island is still changing width.
    var inset: CGFloat
    var top: CGFloat
    var size: CGSize
    var radius: CGFloat = 0
}

extension IslandModel {
    func artworkSpot(for p: Presentation) -> HeroSpot? {
        let ui = UIScale(unit: geometry.unit)
        func spot(inset: CGFloat, top: CGFloat, side: CGFloat, radius: CGFloat) -> HeroSpot {
            HeroSpot(inset: ui(inset), top: top, size: CGSize(width: ui(side), height: ui(side)), radius: ui(radius))
        }
        switch p {
        case .compact(.music), .compact(.musicAndTimer):
            return spot(inset: Layout.artworkInset, top: (geometry.notchHeight - ui(22)) / 2, side: 22, radius: 6)
        case .hud(.track):
            return spot(inset: Layout.bannerPadding, top: geometry.notchHeight + ui(Layout.bannerImageTop), side: Layout.bannerImage, radius: 9)
        case .expanded where showsPlayer:
            return spot(inset: Layout.sidePadding, top: playerTop, side: Layout.playerImage, radius: 11)
        default:
            return nil
        }
    }

    func waveformSpot(for p: Presentation) -> HeroSpot? {
        let ui = UIScale(unit: geometry.unit)
        func spot(inset: CGFloat, centerY: CGFloat, size: CGSize) -> HeroSpot {
            HeroSpot(inset: ui(inset), top: centerY - ui(size.height) / 2, size: CGSize(width: ui(size.width), height: ui(size.height)))
        }
        switch p {
        case .compact(.music):
            return spot(inset: Layout.artworkInset, centerY: geometry.notchHeight / 2, size: CGSize(width: 18, height: 14))
        case .hud(.track):
            let centerY = geometry.notchHeight + ui(Layout.bannerImageTop + Layout.bannerImage / 2)
            return spot(inset: Layout.bannerPadding, centerY: centerY, size: Layout.waveform)
        case .expanded where showsPlayer:
            return spot(inset: Layout.sidePadding, centerY: playerTop + ui(Layout.playerImage / 2), size: Layout.waveform)
        default:
            return nil
        }
    }

    private var playerTop: CGFloat {
        geometry.notchHeight + ((timer.isActive ? Layout.timerRowHeight : 0) + Layout.rowTopPadding) * geometry.unit
    }
}

struct HeroArtwork: View {
    let nowPlaying: NowPlayingService
    let spot: HeroSpot
    let isExpanded: Bool

    var body: some View {
        ArtworkView(image: nowPlaying.artwork, size: spot.size.width, radius: spot.radius)
            // Steps back while paused, like the cover in Music.
            .scaleEffect(isExpanded && !nowPlaying.isPlaying ? 0.88 : 1)
            .animation(.spring(duration: 0.45, bounce: 0.3), value: nowPlaying.isPlaying)
            .onTapGesture { nowPlaying.openSourceApp() }
            .help("Open \(nowPlaying.appName ?? "player")")
            .allowsHitTesting(isExpanded)
            .padding(.leading, spot.inset)
            .padding(.top, spot.top)
    }
}

struct HeroWaveform: View {
    let nowPlaying: NowPlayingService
    let spot: HeroSpot

    var body: some View {
        WaveformView(color: nowPlaying.accent, isPlaying: nowPlaying.isPlaying, bars: 5)
            .frame(width: spot.size.width, height: spot.size.height)
            .allowsHitTesting(false)
            .padding(.trailing, spot.inset)
            .padding(.top, spot.top)
    }
}
