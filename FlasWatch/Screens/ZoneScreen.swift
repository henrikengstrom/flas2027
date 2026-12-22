import SwiftUI
import FlasCore

/// The home screen. Answers one question from the handlebars: am I in zone,
/// and what is the trainer doing about it. Out of zone, the colour takes the
/// edge, the chip and the number, so it reads without focusing on digits.
struct ZoneScreen: View {
    let snapshot: SessionSnapshot
    @Environment(\.ridePaused) private var paused

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                GaugeArc(heartRate: snapshot.heartRate, zones: snapshot.zones, state: snapshot.zoneState)
                VStack(spacing: 2) {
                    Number(text: snapshot.heartRate.map(Format.whole) ?? "–", size: 54, color: numberColor)
                        .flasGlow(glows)
                        .opacity(paused ? 0.5 : 1)
                    if let guardKind = activeGuard {
                        // A guard is the moment the words matter: full size, two lines.
                        Text(guardKind.message)
                            .font(FlasFont.body(12))
                            .foregroundStyle(FlasColor.white)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .frame(maxWidth: 140)
                    } else {
                        Label2(text: subtitle)
                    }
                }
                .offset(y: 8)
            }
            .frame(maxWidth: .infinity)
            .layoutPriority(1)
            HStack(spacing: 6) {
                Tile {
                    HStack(alignment: .firstTextBaseline, spacing: 2) {
                        Number(text: "\(snapshot.targetWatts)", size: 20)
                        Text(" W").font(FlasFont.number(12)).foregroundStyle(FlasColor.white)
                        Text(Format.signed(snapshot.lastChange))
                            .font(FlasFont.number(11))
                            .foregroundStyle(changeColor)
                    }
                    Label2(text: "ERG TARGET")
                }
                Tile {
                    Number(text: Format.clock(snapshot.elapsed), size: 20)
                    Label2(text: "OF \(Format.clock(snapshot.duration))")
                }
            }
        }
        .padding(.horizontal, 4)
        .flasHeader { Chip(text: chip.text, color: chip.color) }
        .overlay {
            if let edge = edgeColor {
                RoundedRectangle(cornerRadius: 40).strokeBorder(edge, lineWidth: 3).ignoresSafeArea()
            }
        }
    }

    private var glows: Bool { snapshot.zoneState == .inZone && snapshot.activeGuards.isEmpty && !paused }

    private var activeGuard: GuardKind? {
        snapshot.activeGuards.sorted(by: { $0.rawValue < $1.rawValue }).first
    }

    private var numberColor: Color {
        switch snapshot.zoneState {
        case .above?: FlasColor.amber
        case .below? where snapshot.phase == .hold: FlasColor.steel
        default: FlasColor.white
        }
    }

    private var edgeColor: Color? {
        guard snapshot.phase == .hold, let state = snapshot.zoneState, state != .inZone else { return nil }
        return state.color
    }

    /// A routine trim is dim; amber only while easing off above the zone.
    private var changeColor: Color {
        snapshot.zoneState == .above ? FlasColor.amber : FlasColor.dim
    }

    private var chip: (text: String, color: Color) {
        if paused { return ("PAUSED", FlasColor.dim) }
        if let guardKind = activeGuard {
            return (guardKind.title, FlasColor.red)
        }
        switch snapshot.phase {
        case .warmUp: return ("WARM-UP", FlasColor.dim)
        case .coolDown: return ("COOL-DOWN", FlasColor.dim)
        case .finished: return ("DONE", FlasColor.dim)
        case .hold:
            let holdLabel = snapshot.mode.isPower ? "Z2 WATTS" : "Z2 HOLD"
            switch snapshot.zoneState {
            case .above?: return ("EASING", FlasColor.amber)
            case .below?: return ("BUILDING", FlasColor.steel)
            default: return (holdLabel, FlasColor.ice)
            }
        }
    }

    private var subtitle: String {
        switch snapshot.zoneState {
        case .above? where snapshot.phase == .hold:
            return "\(snapshot.bpmOutOfZone) OVER · \(Format.shortClock(snapshot.secondsOutOfZone))"
        case .below? where snapshot.phase == .hold:
            return "\(snapshot.bpmOutOfZone) UNDER · \(Format.shortClock(snapshot.secondsOutOfZone))"
        default:
            return "BPM · TARGET \(snapshot.targetHR)"
        }
    }
}

/// Wrist down: heart rate, the arc and elapsed time, dimmed, no glow.
struct AlwaysOnView: View {
    let snapshot: SessionSnapshot
    @Environment(\.ridePaused) private var paused

    var body: some View {
        VStack(spacing: 2) {
            ZStack {
                GaugeArc(heartRate: snapshot.heartRate, zones: snapshot.zones, state: snapshot.zoneState, dimmed: true)
                Number(text: snapshot.heartRate.map(Format.whole) ?? "–", size: 50, color: FlasColor.dim)
                    .offset(y: 10)
            }
            Number(text: Format.clock(snapshot.elapsed), size: 22, color: FlasColor.dim)
            if paused { Label2(text: "PAUSED") }
        }
        .padding(.horizontal, 6)
    }
}
