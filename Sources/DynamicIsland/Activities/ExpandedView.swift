import SwiftUI

struct ExpandedView: View {
    let model: IslandModel
    @Environment(\.ui) private var ui

    var body: some View {
        VStack(spacing: 0) {
            ExpandedHeader(model: model)
                .modifier(Reveal(order: 1))
                .frame(height: model.geometry.notchHeight)
            if model.timer.isActive {
                TimerRow(timer: model.timer)
                    .modifier(Reveal(order: 0))
                    .frame(height: ui(Layout.timerRowHeight))
            }
            if model.showsPlayer {
                PlayerView(nowPlaying: model.nowPlaying)
                    .frame(height: ui(Layout.playerHeight))
            } else {
                NothingPlayingView(nowPlaying: model.nowPlaying)
                    .modifier(Reveal(order: 1))
                    .frame(height: ui(Layout.placeholderHeight))
            }
            if !model.timer.isActive {
                TimerPresetsView(timer: model.timer)
                    .modifier(Reveal(order: 3))
                    .frame(height: ui(Layout.presetsHeight))
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Header (the band beside the notch)

private struct ExpandedHeader: View {
    let model: IslandModel
    @Environment(\.ui) private var ui

    var body: some View {
        let earWidth = max(0, (model.expandedWidth - model.geometry.earGap) / 2 - ui(Layout.sidePadding))
        HStack(spacing: 0) {
            leading
                .frame(width: earWidth, alignment: .leading)
            Spacer(minLength: 0)
            BatteryStatus(battery: model.battery)
                .frame(width: earWidth, alignment: .trailing)
        }
        .padding(.horizontal, ui(Layout.sidePadding))
    }

    @ViewBuilder
    private var leading: some View {
        if model.showsPlayer, let name = model.nowPlaying.appName {
            HStack(spacing: ui(6)) {
                if let icon = model.nowPlaying.appIcon {
                    Image(nsImage: icon)
                        .resizable()
                        .frame(width: ui(16), height: ui(16))
                }
                Text(name)
                    .font(.system(size: ui(12), weight: .medium))
                    .foregroundStyle(Color.islandSecondary)
                    .lineLimit(1)
            }
        } else {
            Text(Date.now, format: .dateTime.weekday(.abbreviated).day().month(.abbreviated))
                .font(.system(size: ui(12.5), weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
        }
    }
}

private struct BatteryStatus: View {
    let battery: BatteryService
    @Environment(\.ui) private var ui

    var body: some View {
        if battery.hasBattery {
            HStack(spacing: ui(6)) {
                Text("\(battery.level)%")
                    .font(.system(size: ui(12), weight: .medium).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.85))
                BatteryGlyph(level: battery.level, tint: battery.tint, showsBolt: battery.isPluggedIn)
            }
        }
    }
}

// MARK: - Music player

private struct PlayerView: View {
    let nowPlaying: NowPlayingService
    @Environment(\.ui) private var ui

    var body: some View {
        VStack(spacing: ui(8)) {
            HStack(spacing: ui(12)) {
                Color.clear.frame(width: ui(Layout.playerImage))

                VStack(alignment: .leading, spacing: ui(1)) {
                    MarqueeText(
                        text: nowPlaying.track?.title ?? "",
                        size: ui(14),
                        weight: .semibold,
                        color: .white,
                        height: ui(19)
                    )
                    MarqueeText(
                        text: nowPlaying.track?.artist ?? "",
                        size: ui(12.5),
                        weight: .regular,
                        color: NSColor(Color.islandSecondary),
                        height: ui(16)
                    )
                }
                .id(nowPlaying.trackKey)
                .transition(.softSwap)
                .modifier(Reveal(order: 0))

                Color.clear.frame(width: ui(Layout.waveform.width))
            }
            .frame(height: ui(Layout.playerImage))
            .animation(.smooth(duration: 0.35), value: nowPlaying.trackKey)

            TimelineView(TickSchedule(interval: 0.5, isRunning: nowPlaying.isPlaying)) { context in
                ProgressRow(
                    elapsed: nowPlaying.elapsed(at: context.date),
                    duration: nowPlaying.track?.duration ?? 0,
                    onSeek: { nowPlaying.seek(to: $0) }
                )
            }
            .frame(height: ui(14))
            .modifier(Reveal(order: 1))

            HStack(spacing: ui(30)) {
                ControlButton(symbol: "backward.fill", size: ui(17), lean: -ui(4)) { nowPlaying.previous() }
                ControlButton(symbol: nowPlaying.isPlaying ? "pause.fill" : "play.fill", size: ui(23)) {
                    nowPlaying.togglePlayPause()
                }
                ControlButton(symbol: "forward.fill", size: ui(17), lean: ui(4)) { nowPlaying.next() }
            }
            .frame(height: ui(32))
            .modifier(Reveal(order: 2))
        }
        .padding(.top, ui(Layout.rowTopPadding))
        .padding(.horizontal, ui(Layout.sidePadding))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct NothingPlayingView: View {
    let nowPlaying: NowPlayingService
    @Environment(\.ui) private var ui

    var body: some View {
        HStack(spacing: ui(12)) {
            ArtworkView(image: nil, size: ui(48), radius: ui(10))
            Text("Not Playing")
                .font(.system(size: ui(14), weight: .semibold))
                .foregroundStyle(Color.islandSecondary)
            Spacer(minLength: ui(8))
            ControlButton(symbol: "play.fill", size: ui(18)) { nowPlaying.play() }
        }
        .padding(.top, ui(Layout.rowTopPadding))
        .padding(.horizontal, ui(Layout.sidePadding))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

// MARK: - Timer

/// The time left runs around the pause button, as in the Timers app.
private struct TimerRow: View {
    let timer: TimerService
    @Environment(\.ui) private var ui

    var body: some View {
        HStack(spacing: ui(12)) {
            Button { timer.isPaused ? timer.resume() : timer.pause() } label: {
                TimerRing(timer: timer, size: ui(38), lineWidth: ui(3)) {
                    SwapSymbol(name: timer.isPaused ? "play.fill" : "pause.fill", size: ui(13), weight: .bold)
                }
                .contentShape(Circle())
            }
            .buttonStyle(PressScaleStyle())
            .accessibilityLabel(timer.isPaused ? "Resume" : "Pause")

            RollingCountdown(timer: timer)
                .font(.system(size: ui(27), weight: .regular).monospacedDigit())
                .foregroundStyle(Color.timerOrange.opacity(timer.isPaused ? 0.55 : 1))
                .animation(.easeInOut(duration: 0.2), value: timer.isPaused)

            Spacer(minLength: ui(8))

            CircleButton(action: { timer.add(seconds: 60) }) {
                Text("+1m").font(.system(size: ui(11.5), weight: .semibold))
            }
            .accessibilityLabel("Add a minute")
            CircleButton(action: { timer.cancel() }) {
                Symbol(name: "xmark", size: ui(13), weight: .bold)
            }
            .accessibilityLabel("Cancel timer")
        }
        .padding(.top, ui(Layout.rowTopPadding))
        .padding(.horizontal, ui(Layout.sidePadding))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

/// Digits roll as they change. That redraws every second, so it's only used while
/// the island is open; the compact countdown is plain text.
private struct RollingCountdown: View {
    let timer: TimerService

    private var end: Date? {
        if case .running(let end) = timer.state { return end }
        return nil
    }

    var body: some View {
        // A hair after each full second, so rounding never lands on the wrong side of it.
        TimelineView(TickSchedule(interval: 1, isRunning: end != nil, anchor: end?.addingTimeInterval(0.02))) { context in
            let text = TimerService.format(timer.remaining(at: context.date))
            Text(text)
                .contentTransition(.numericText(countsDown: true))
                .animation(.snappy(duration: 0.3), value: text)
                .lineLimit(1)
        }
    }
}

private struct TimerPresetsView: View {
    let timer: TimerService
    @Environment(\.ui) private var ui

    var body: some View {
        HStack(spacing: ui(8)) {
            VStack(alignment: .leading, spacing: 0) {
                Text("Timer")
                    .font(.system(size: ui(12.5), weight: .semibold))
                    .foregroundStyle(.white)
                Text("Minutes")
                    .font(.system(size: ui(11)))
                    .foregroundStyle(Color.islandSecondary)
            }
            Spacer(minLength: ui(6))
            ForEach([1, 5, 10, 15, 25], id: \.self) { minutes in
                PresetButton(minutes: minutes) { timer.start(seconds: TimeInterval(minutes * 60)) }
            }
        }
        .padding(.top, ui(8))
        .padding(.horizontal, ui(Layout.sidePadding))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}
