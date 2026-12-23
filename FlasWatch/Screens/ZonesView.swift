import SwiftUI
import FlasCore

/// Settings → Zones: the table and the way to set Zone 2 yourself.
struct ZonesSettingsView: View {
    @Bindable var profiles: ProfileStore

    var body: some View {
        if let zones = profiles.zones, let profile = profiles.profile {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    ZonesTable(zones: zones, indicative: profile.onHRMedication)
                    OptionRow(label: "ZONE 2", value: zone2RowText(zones, custom: profile.zone2Ceiling != nil)) {
                        ZoneAdjustView(
                            base: profile,
                            floor: Binding(get: { profiles.profile?.zone2Floor }, set: { profiles.profile?.zone2Floor = $0 }),
                            ceiling: Binding(get: { profiles.profile?.zone2Ceiling }, set: { profiles.profile?.zone2Ceiling = $0 })
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
            .navigationTitle("Zones")
        } else {
            ContentUnavailableView("No zones yet", systemImage: "heart.text.square",
                                   description: Text("Set your numbers first."))
                .navigationTitle("Zones")
        }
    }
}

/// "115–130 · set by you", or "Adjust" while a formula sets it.
@MainActor
func zone2RowText(_ zones: ZoneTable, custom: Bool) -> String {
    custom ? "\(zones.zone2.lowerBound)–\(zones.zone2.upperBound) · set by you" : "Adjust"
}

/// Set Zone 2 from both ends, e.g. the top from a talk test. Tap Bottom or
/// Top, turn the crown, and the table below follows: every zone takes Zone 2's
/// width. "Use formula" goes back to the calculated zones.
struct ZoneAdjustView: View {
    /// The profile as it stands; its Zone 2 fields are what this screen sets.
    let base: RiderProfile
    @Binding var floor: Int?
    @Binding var ceiling: Int?

    private enum End { case bottom, top }
    @State private var editing: End = .top
    @FocusState private var crownFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    endTile(.bottom, value: preview.zone2.lowerBound)
                    endTile(.top, value: preview.zone2.upperBound)
                }
                .focusable()
                .focused($crownFocused)
                .focusEffectDisabled()
                .digitalCrownRotation(crown, from: crownRange.lowerBound, through: crownRange.upperBound,
                                      by: 1, sensitivity: .medium, isContinuous: false)
                // A fresh crown state for each end, so it starts from that end's value.
                .id(editing)
                .onAppear { crownFocused = true }

                Label2(text: "TAP AN END · TURN THE CROWN")
                    .frame(maxWidth: .infinity)

                ZonesTable(zones: preview, indicative: base.onHRMedication)

                if ceiling != nil {
                    Button {
                        floor = nil
                        ceiling = nil
                    } label: {
                        Label("Use formula", systemImage: "arrow.uturn.backward")
                            .font(FlasFont.body(13))
                            .foregroundStyle(FlasColor.dim)
                            .frame(maxWidth: .infinity, minHeight: 36)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Zone 2")
    }

    private func endTile(_ end: End, value: Int) -> some View {
        let picked = editing == end
        return Button {
            editing = end
        } label: {
            VStack(alignment: .leading, spacing: 1) {
                Label2(text: end == .bottom ? "BOTTOM" : "TOP", color: picked ? FlasColor.ice : FlasColor.dim)
                Number(text: "\(value)", size: 26, color: picked ? FlasColor.ice : FlasColor.white)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14).fill(FlasColor.panel))
            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(picked ? FlasColor.ice : FlasColor.line, lineWidth: picked ? 2 : 1))
            .contentShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(end == .bottom ? "Bottom" : "Top") of Zone 2, \(value) bpm")
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    /// Zones as they'd be with what's on screen, before any learned drift nudge.
    private var preview: ZoneTable {
        var profile = base
        profile.zone2Floor = floor
        profile.zone2Ceiling = ceiling
        return ZoneCalculator.table(for: profile, ceilingAdjustment: 0)
    }

    /// Keeps Zone 2 at least 5 beats wide and its top 10 under max HR.
    private var crownRange: ClosedRange<Double> {
        let zone2 = preview.zone2
        switch editing {
        case .bottom: return 70...Double(zone2.upperBound - 4)
        case .top: return Double(zone2.lowerBound + 4)...Double(preview.maxHR - 10)
        }
    }

    /// The crown moves the picked end; both ends are then the rider's.
    private var crown: Binding<Double> {
        Binding(
            get: { Double(editing == .bottom ? preview.zone2.lowerBound : preview.zone2.upperBound) },
            set: { newValue in
                let zone2 = preview.zone2
                let beats = Int(newValue.rounded())
                switch editing {
                case .bottom:
                    floor = min(max(beats, 70), zone2.upperBound - 4)
                    ceiling = zone2.upperBound
                case .top:
                    floor = zone2.lowerBound
                    ceiling = min(max(beats, zone2.lowerBound + 4), preview.maxHR - 10)
                }
            }
        )
    }
}

/// The zones as their own page.
struct ZonesView: View {
    let zones: ZoneTable
    let indicative: Bool

    var body: some View {
        ScrollView {
            ZonesTable(zones: zones, indicative: indicative)
                .padding(.horizontal, 4)
        }
        .navigationTitle("Zones")
    }
}

/// The five zones, with the method named so a guess reads differently from a measurement.
struct ZonesTable: View {
    let zones: ZoneTable
    let indicative: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            ForEach([5, 4, 3, 2, 1], id: \.self) { zone in
                let range = zones.range(zone: zone)
                HStack(spacing: 8) {
                    Text("Z\(zone)")
                        .font(FlasFont.label(12))
                        .foregroundStyle(color(zone))
                        .frame(width: 24, alignment: .leading)
                    ZoneStrip(width: range.count, color: color(zone), lit: zone == 2)
                    Number(text: "\(range.lowerBound)–\(range.upperBound)", size: 15, color: zone == 2 ? FlasColor.ice : FlasColor.white)
                        .frame(width: 70, alignment: .trailing)
                }
            }
            Text(methodLine)
                .font(FlasFont.body(12))
                .foregroundStyle(FlasColor.dim)
                .padding(.top, 4)
        }
    }

    private func color(_ zone: Int) -> Color {
        switch zone {
        case 1: FlasColor.steel
        case 2: FlasColor.ice
        default: FlasColor.amber
        }
    }

    private var methodLine: String {
        var line = zones.method.label + " · refines as you ride"
        if zones.ceilingAdjustment != 0 { line += " (ceiling \(zones.ceilingAdjustment > 0 ? "+" : "")\(zones.ceilingAdjustment))" }
        if indicative { line += ". Indicative only: your medication changes heart rate." }
        return line
    }
}

/// One segment per two beats of the zone's width.
private struct ZoneStrip: View {
    let width: Int
    let color: Color
    let lit: Bool

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<max(width / 2, 2), id: \.self) { _ in
                RoundedRectangle(cornerRadius: 1)
                    .fill(lit ? color : color.opacity(0.45))
                    .frame(width: 4, height: 10)
            }
            Spacer(minLength: 0)
        }
    }
}
