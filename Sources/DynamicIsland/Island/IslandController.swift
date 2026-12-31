import AppKit
import SwiftUI

/// A borderless, click-through panel pinned to the top of the screen, above the menu bar.
final class IslandPanel: NSPanel {
    init() {
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        // Must sit above the menu bar so it can cover the notch area. (Don't set
        // `isFloatingPanel` — it silently resets the level to `.floating`.)
        level = NSWindow.Level(rawValue: NSWindow.Level.mainMenu.rawValue + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        becomesKeyOnlyIfNeeded = true
        ignoresMouseEvents = true
        acceptsMouseMovedEvents = true
        animationBehavior = .none
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    // AppKit would otherwise push the window below the menu bar.
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

/// An invisible window over the island that reports the pointer arriving, so the app
/// sleeps while the pointer moves anywhere else on screen. The island's own window
/// can't do this: it is larger than the island and has to let clicks through.
final class PointerSensor: NSPanel {
    var onPointer: (() -> Void)?
    var onClick: (() -> Void)?

    init(above panel: NSPanel) {
        super.init(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = NSWindow.Level(rawValue: panel.level.rawValue + 1)
        collectionBehavior = panel.collectionBehavior
        isMovable = false
        isReleasedWhenClosed = false
        hidesOnDeactivate = false
        animationBehavior = .none
        ignoresMouseEvents = false  // Set explicitly, or clicks pass through clear windows.

        let view = NSView()
        view.addTrackingArea(NSTrackingArea(
            rect: .zero, options: [.mouseEnteredAndExited, .mouseMoved, .activeAlways, .inVisibleRect], owner: self
        ))
        contentView = view
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }

    override func mouseEntered(with event: NSEvent) { onPointer?() }
    override func mouseMoved(with event: NSEvent) { onPointer?() }
    // Only when a click beats the pointer events; normally the island is in charge by then.
    override func mouseDown(with event: NSEvent) { onPointer?(); onClick?() }
    override func rightMouseDown(with event: NSEvent) { onPointer?() }
}

final class IslandHostingView<Content: View>: NSHostingView<Content> {
    var onSwipe: ((SwipeTracker.Direction) -> Void)?
    private var swipe = SwipeTracker()

    required init(rootView: Content) {
        super.init(rootView: rootView)
    }

    @MainActor required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func scrollWheel(with event: NSEvent) {
        if let direction = swipe.track(event) { onSwipe?(direction) }
    }
}

@MainActor
final class IslandController {
    private let model: IslandModel
    private let panel = IslandPanel()
    private let sensor: PointerSensor
    /// Only installed while the pointer is on the island, to notice it leaving.
    private var monitors: [Any] = []
    private var hitRect = CGRect.zero
    private var settleTask: Task<Void, Never>?

    init(model: IslandModel) {
        self.model = model
        sensor = PointerSensor(above: panel)

        let host = IslandHostingView(rootView: IslandRootView(model: model))
        host.onSwipe = { [weak model] in model?.handleSwipe($0) }
        host.sizingOptions = []
        host.safeAreaRegions = []  // The notch would otherwise inset everything by its height.
        panel.contentView = host

        relayout()
        panel.orderFrontRegardless()
        sensor.onPointer = { [weak self] in self?.updatePointer() }
        sensor.onClick = { [weak model] in model?.handleTap() }
        trackHitRect()
        updatePointer()
        observeEnvironment()
    }

    func relayout() {
        guard let screen = targetScreen() else { return }
        let geometry = IslandGeometry(screen: screen, sizeScale: model.settings.sizeScale)
        if model.geometry != geometry {
            // Snap rather than spring: the window resizes at once and would clip the animation.
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) { model.geometry = geometry }
        }

        // Sized for the largest state; a smaller window is cheaper to composite.
        let u = geometry.unit
        let width = min(screen.frame.width, model.expandedWidth + 40 * u)
        let tallest = (Layout.timerRowHeight + Layout.playerHeight + Layout.bottomPadding + 12) * u
        let height = min(screen.frame.height * 0.6, geometry.notchHeight + tallest)
        let frame = NSRect(x: geometry.centerX - width / 2, y: geometry.screenTop - height, width: width, height: height)
        if panel.frame != frame { panel.setFrame(frame, display: true) }
    }

    private func targetScreen() -> NSScreen? {
        if model.settings.preferMainDisplay, let main = NSScreen.screens.first {
            return main  // The screen that holds the menu bar.
        }
        return NSScreen.screens.first { $0.safeAreaInsets.top > 0 } ?? NSScreen.main ?? NSScreen.screens.first
    }

    // MARK: Pointer

    /// Follows the island's shape, and re-checks the pointer when the island changes
    /// under a still cursor.
    private func trackHitRect() {
        hitRect = withObservationTracking {
            model.hitRect
        } onChange: { [weak self] in
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.trackHitRect()
                    self?.updatePointer()
                }
            }
        }
        if sensor.frame != hitRect { sensor.setFrame(hitRect, display: false) }
    }

    private func updatePointer() {
        var inside = hitRect.contains(NSEvent.mouseLocation)
        // Keep the island open while dragging (e.g. scrubbing) even if the pointer slips out.
        if !inside, model.isHovering, NSEvent.pressedMouseButtons & 1 == 1 { inside = true }
        setPointerInside(inside)
        model.setHovering(inside)
    }

    /// Hands the pointer over between the sensor (waiting) and the island (in use).
    private func setPointerInside(_ inside: Bool) {
        if panel.ignoresMouseEvents == inside { panel.ignoresMouseEvents = !inside }
        if inside {
            if sensor.isVisible { sensor.orderOut(nil) }
            installMonitors()
        } else {
            removeMonitors()
            if !sensor.isVisible { sensor.orderFrontRegardless() }
        }
    }

    private func installMonitors() {
        guard monitors.isEmpty else { return }
        let mask: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .leftMouseDown, .leftMouseUp, .rightMouseDown]
        if let global = NSEvent.addGlobalMonitorForEvents(matching: mask, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.updatePointer() }
        }) {
            monitors.append(global)
        }
        if let local = NSEvent.addLocalMonitorForEvents(matching: mask, handler: { [weak self] event in
            MainActor.assumeIsolated { self?.updatePointer() }
            return event
        }) {
            monitors.append(local)
        }
    }

    private func removeMonitors() {
        monitors.forEach(NSEvent.removeMonitor)
        monitors.removeAll()
    }

    private func orderFront() {
        panel.orderFrontRegardless()
        if !model.isHovering { sensor.orderFrontRegardless() }
    }

    // MARK: Screens & spaces

    /// Connecting a display or changing the resolution sends a burst of notifications,
    /// and NSScreen can report half-updated values in between (the system may also still
    /// move windows around). Following each step makes the island jump, so lay out once
    /// the burst is over, and again a little later to be sure.
    private func screensChanged() {
        model.ignoreSystemBrightnessChanges()
        settleTask?.cancel()
        settleTask = Task { [weak self] in
            for delay in [0.3, 1.0] {
                try? await Task.sleep(for: .seconds(delay))
                guard !Task.isCancelled, let self else { return }
                self.relayout()
                self.orderFront()
            }
        }
    }

    private func observeEnvironment() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.screensChanged() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.orderFront() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.relayout()
                self?.orderFront()
            }
        }
    }
}
