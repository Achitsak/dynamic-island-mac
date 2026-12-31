import SwiftUI

struct HUDView: View {
    let hud: HUD
    let model: IslandModel
    @Environment(\.ui) private var ui

    private var notchGap: CGFloat { model.geometry.earGap }

    var body: some View {
        switch hud {
        case .volume(let level, let muted):
            levelHUD(
                // Lights one more wave per third, without the symbol changing size.
                symbol: muted
                    ? Symbol(name: "speaker.slash.fill", size: ui(13))
                    : Symbol(name: "speaker.wave.3.fill", size: ui(13), level: Double((level * 3).rounded(.up) / 3)),
                label: muted ? "Muted" : Self.percent(level),
                value: muted ? 0 : level
            )

        case .brightness(let level):
            levelHUD(
                symbol: Symbol(name: level < 0.5 ? "sun.min.fill" : "sun.max.fill", size: ui(13)),
                label: Self.percent(level),
                value: level
            )

        case .charging(let level):
            batteryHUD("Charging", level: level, tint: .islandGreen, isCharging: true)

        case .lowBattery(let level):
            batteryHUD("Low Battery", level: level, tint: .islandRed, isCharging: false)

        case .bluetooth(let name, let symbol, let connected):
            Banner(title: name, subtitle: connected ? "Connected" : "Disconnected", notchHeight: model.geometry.notchHeight) {
                Symbol(name: symbol, size: ui(26), weight: .regular)
                    .foregroundStyle(.white.opacity(connected ? 1 : 0.55))
            } trailing: {
                if connected {
                    Symbol(name: "checkmark.circle.fill", size: ui(20))
                        .foregroundStyle(Color.islandGreen)
                        .modifier(PopIn())
                }
            }

        case .track:
            Banner(
                title: model.nowPlaying.track?.title ?? "",
                subtitle: model.nowPlaying.track?.artist ?? "",
                notchHeight: model.geometry.notchHeight
            ) {
                Color.clear
            } trailing: {
                Color.clear.frame(width: ui(Layout.waveform.width), height: ui(Layout.waveform.height))
            }

        case .timerDone:
            Banner(title: "Timer Done", subtitle: timerLength, notchHeight: model.geometry.notchHeight) {
                Symbol(name: "timer", size: ui(20))
                    .foregroundStyle(Color.timerOrange)
                    .frame(width: ui(40), height: ui(40))
                    .background(Circle().fill(Color.timerOrange.opacity(0.2)))
                    .modifier(PopIn(delay: 0.1))
            } trailing: {
                Button {
                    model.timer.dismissAlert()
                } label: {
                    Text("Stop")
                        .font(.system(size: ui(14), weight: .semibold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, ui(20))
                        .frame(height: ui(34))
                        .background(Capsule().fill(Color.timerOrange))
                }
                .buttonStyle(PressScaleStyle())
            }
        }
    }

    /// "25 min"
    private var timerLength: String {
        Duration.seconds(model.timer.total.rounded())
            .formatted(.units(allowed: [.hours, .minutes, .seconds], width: .abbreviated))
    }

    private static func percent(_ level: Float) -> String {
        "\(Int((level * 100).rounded()))%"
    }

    /// The label stays neutral; colour is kept for the value.
    private func batteryHUD(_ title: String, level: Int, tint: Color, isCharging: Bool) -> some View {
        ears {
            Text(title)
                .font(.system(size: ui(13), weight: .semibold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        } trailing: {
            HStack(spacing: ui(5)) {
                Text("\(level)%")
                    .font(.system(size: ui(13), weight: .semibold).monospacedDigit())
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                BatteryGlyph(level: level, tint: tint, showsBolt: isCharging, fillsIn: isCharging)
            }
        }
    }

    private func levelHUD(symbol: Symbol, label: String, value: Float) -> some View {
        ears {
            HStack(spacing: ui(6)) {
                symbol.frame(width: ui(21), alignment: .leading)
                Text(label)
                    .font(.system(size: ui(13), weight: .semibold).monospacedDigit())
                    .fixedSize()
            }
            .foregroundStyle(.white)
        } trailing: {
            LevelBar(value: Double(value))
                .frame(height: ui(6))
                .padding(.leading, ui(4))
        }
    }

    private func ears<L: View, T: View>(@ViewBuilder _ leading: () -> L, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 0) {
            leading().frame(maxWidth: .infinity, alignment: .leading)
            Color.clear.frame(width: notchGap)
            trailing().frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(.horizontal, ui(Layout.earPadding))
        .frame(height: model.geometry.notchHeight)
    }
}

/// The one layout for everything that drops down from the notch: a picture, two
/// lines of text and something on the right.
private struct Banner<Leading: View, Trailing: View>: View {
    let title: String
    let subtitle: String
    let notchHeight: CGFloat
    @ViewBuilder let leading: () -> Leading
    @ViewBuilder let trailing: () -> Trailing
    @Environment(\.ui) private var ui

    var body: some View {
        HStack(spacing: ui(12)) {
            leading()
                .frame(width: ui(Layout.bannerImage), height: ui(Layout.bannerImage))
            VStack(alignment: .leading, spacing: ui(1)) {
                Text(title)
                    .font(.system(size: ui(14), weight: .semibold))
                    .foregroundStyle(.white)
                if !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: ui(12.5)))
                        .foregroundStyle(Color.islandSecondary)
                }
            }
            .lineLimit(1)
            Spacer(minLength: ui(8))
            trailing()
        }
        .modifier(Reveal())
        .padding(.horizontal, ui(Layout.bannerPadding))
        .padding(.top, notchHeight + ui(Layout.bannerImageTop))
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

private struct LevelBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.22))
                Capsule()
                    .fill(Color.white)
                    .frame(width: max(geo.size.height, geo.size.width * min(max(value, 0), 1)))
                    .opacity(value > 0 ? 1 : 0)
            }
            .animation(.smooth(duration: 0.22), value: value)
        }
    }
}
