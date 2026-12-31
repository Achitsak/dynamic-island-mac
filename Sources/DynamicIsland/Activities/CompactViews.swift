import SwiftUI

/// Countdown on the right. On the left: the album art when music is also
/// playing, otherwise the time left as a ring.
struct CompactTimerView: View {
    let timer: TimerService
    let leavesRoomForArtwork: Bool
    let notchGap: CGFloat
    @Environment(\.ui) private var ui

    var body: some View {
        HStack(spacing: 0) {
            Group {
                if leavesRoomForArtwork {
                    Color.clear
                } else {
                    TimerRing(timer: timer, size: ui(17), lineWidth: ui(2.6)) {
                        if timer.isPaused { Symbol(name: "pause.fill", size: ui(7), weight: .bold) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: notchGap)
            HStack(spacing: ui(4)) {
                if leavesRoomForArtwork {
                    Symbol(name: timer.isPaused ? "pause.fill" : "timer", size: ui(11), weight: .bold)
                }
                CountdownText(timer: timer)
                    .font(.system(size: ui(13.5), weight: .semibold).monospacedDigit())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .foregroundStyle(Color.timerOrange)
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, ui(Layout.earPadding))
    }
}

/// Power coming in and the level, taking turns on the left; time to full on the right.
struct CompactChargingView: View {
    let battery: BatteryService
    let notchGap: CGFloat
    @Environment(\.ui) private var ui

    private static let turn: TimeInterval = 10

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: ui(3)) {
                Symbol(name: "bolt.fill", size: ui(11), weight: .bold)
                // Only ticks while this view is on screen.
                TimelineView(.periodic(from: Date(timeIntervalSinceReferenceDate: 0), by: Self.turn)) { context in
                    let index = Int((context.date.timeIntervalSinceReferenceDate / Self.turn).rounded())
                    let watts = index.isMultiple(of: 2) ? battery.inputWatts : nil
                    Text(watts.map { "\($0)W" } ?? "\(battery.level)%")
                        .animation(.easeInOut(duration: 0.3), value: watts == nil)
                }
            }
            .foregroundStyle(Color.islandGreen)
            .frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: notchGap)
            Group {
                if let minutes = battery.minutesToFull {
                    Text(BatteryService.formatDuration(minutes: minutes))
                        .foregroundStyle(.white)
                } else {
                    // Still estimating. A battery rather than the level, so it can't be
                    // mistaken for a time.
                    BatteryGlyph(level: battery.level, tint: .islandGreen)
                }
            }
            .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .font(.system(size: ui(13), weight: .semibold).monospacedDigit())
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, ui(Layout.earPadding))
    }
}

/// Empties as the timer runs, in steps too small to notice.
struct TimerRing<Content: View>: View {
    let timer: TimerService
    let size: CGFloat
    let lineWidth: CGFloat
    @ViewBuilder let content: () -> Content

    var body: some View {
        TimelineView(TickSchedule(interval: max(1, timer.total / 120), isRunning: !timer.isPaused)) { context in
            ZStack {
                Circle().stroke(Color.timerOrange.opacity(0.28), lineWidth: lineWidth)
                Circle()
                    .trim(from: 0, to: timer.fractionRemaining(at: context.date))
                    .stroke(Color.timerOrange, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                content().foregroundStyle(Color.timerOrange)
            }
            .padding(lineWidth / 2)
        }
        .frame(width: size, height: size)
    }
}

struct CountdownText: View {
    let timer: TimerService

    var body: some View {
        switch timer.state {
        case .running(let end) where end > .now:
            Text(timerInterval: Date.now...end, countsDown: true)
        default:
            Text(TimerService.format(timer.remaining(at: .now)))
        }
    }
}

extension Color {
    // The system's colours as they appear in dark mode.
    static let timerOrange = Color(red: 1.0, green: 0.62, blue: 0.04)
    static let islandGreen = Color(red: 0.19, green: 0.82, blue: 0.35)
    static let islandRed = Color(red: 1.0, green: 0.27, blue: 0.23)
    static let islandSecondary = Color(red: 0.92, green: 0.92, blue: 0.96).opacity(0.6)
}
