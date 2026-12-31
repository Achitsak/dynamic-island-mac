import AppKit
import SwiftUI

/// Where the island lives on screen and how big one "unit" is.
///
/// All layout constants are written for a 32pt-tall notch (a MacBook at default
/// scaling) and multiplied by `unit`, so the island keeps the same physical
/// proportions at any display scaling.
struct IslandGeometry: Equatable {
    var centerX: CGFloat
    var screenTop: CGFloat
    var notchWidth: CGFloat
    var notchHeight: CGFloat
    var hasNotch: Bool
    var unit: CGFloat

    static let placeholder = IslandGeometry(
        centerX: 0, screenTop: 0, notchWidth: 185, notchHeight: 32, hasNotch: false, unit: 1
    )

    init(centerX: CGFloat, screenTop: CGFloat, notchWidth: CGFloat, notchHeight: CGFloat, hasNotch: Bool, unit: CGFloat) {
        self.centerX = centerX
        self.screenTop = screenTop
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        self.hasNotch = hasNotch
        self.unit = unit
    }

    init(screen: NSScreen, sizeScale: Double) {
        let frame = screen.frame
        centerX = frame.midX
        screenTop = frame.maxY
        let scale = CGFloat(min(max(sizeScale, 0.7), 1.5))

        if screen.safeAreaInsets.top > 0,
           let left = screen.auxiliaryTopLeftArea,
           let right = screen.auxiliaryTopRightArea {
            hasNotch = true
            notchHeight = screen.safeAreaInsets.top
            notchWidth = max(right.minX - left.maxX, notchHeight * 4)
            // Follow the notch, so the island keeps the same physical size at any
            // resolution (at 1x the notch is 56pt tall instead of ~32).
            unit = min(max(notchHeight / 32, 0.9), 2) * scale
        } else {
            hasNotch = false
            let menuBar = frame.maxY - screen.visibleFrame.maxY
            // Mid-reconfiguration the visible frame can lag behind the frame.
            notchHeight = (4...60).contains(menuBar) ? menuBar : NSStatusBar.system.thickness
            unit = min(max(notchHeight / 28, 0.8), 3) * scale
            notchWidth = 170 * unit
        }
    }

    /// Space between the left and right ears: the notch plus a margin, so nothing
    /// is drawn where the notch would hide it.
    var earGap: CGFloat { notchWidth + 2 * Layout.notchMargin * unit }
}

/// `ui(14)` → 14 points scaled to the current display.
struct UIScale {
    var unit: CGFloat
    func callAsFunction(_ value: CGFloat) -> CGFloat { value * unit }
}

private struct UIScaleKey: EnvironmentKey {
    static let defaultValue = UIScale(unit: 1)
}

extension EnvironmentValues {
    var ui: UIScale {
        get { self[UIScaleKey.self] }
        set { self[UIScaleKey.self] = newValue }
    }
}

/// Base layout metrics (multiplied by `IslandGeometry.unit`).
enum Layout {
    // Side paddings count from the island's frame, but its sides are drawn further in, by
    // the flare at the top (`topRadius`). What's left should be about the bottom corner's
    // radius minus the content's own, so that the two curves run parallel.

    // Compact "ears" on each side of the notch: outer padding + content + notchMargin.
    static let notchMargin: CGFloat = 5
    static let compactTopRadius: CGFloat = 5
    static let artworkInset = compactTopRadius + 8
    static let earPadding = compactTopRadius + 11
    static let musicEar: CGFloat = 40
    static let timerEar: CGFloat = 62
    static let musicTimerEar: CGFloat = 75
    static let chargingEar: CGFloat = 70
    static let volumeEar: CGFloat = 88
    static let batteryEar: CGFloat = 86

    // Expanded island.
    static let expandedWidth: CGFloat = 416
    static let expandedMinEar: CGFloat = 100
    static let expandedTopRadius: CGFloat = 9
    static let sidePadding = expandedTopRadius + 17
    static let rowTopPadding: CGFloat = 6
    static let playerHeight: CGFloat = 128
    static let playerImage: CGFloat = 54
    static let waveform = CGSize(width: 22, height: 17)
    static let placeholderHeight: CGFloat = 64
    static let timerRowHeight: CGFloat = 54
    static let presetsHeight: CGFloat = 44
    static let bottomPadding: CGFloat = 10

    // Banners: track changes, Bluetooth devices, timer finished.
    static let bannerWidth: CGFloat = 346
    static let bannerExtra: CGFloat = 59
    static let bannerTopRadius: CGFloat = 7
    static let bannerPadding = bannerTopRadius + 14
    static let bannerImage: CGFloat = 40
    static let bannerImageTop: CGFloat = 5

    // Hover nudge (only used when hover doesn't expand).
    static let hoverGrowX: CGFloat = 8
    static let hoverGrowY: CGFloat = 2
}
