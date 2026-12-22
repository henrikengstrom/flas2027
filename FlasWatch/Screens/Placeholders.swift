import SwiftUI
import FlasCore

// Replaced in later steps.
struct ZoneScreen: View { let snapshot: SessionSnapshot; var body: some View { Text("Zone") } }
struct EngineScreen: View { let snapshot: SessionSnapshot; var body: some View { Text("Engine") } }
struct ControlScreen: View { let engine: SessionEngine; let snapshot: SessionSnapshot; var body: some View { Text("Control") } }
struct AlwaysOnView: View { let snapshot: SessionSnapshot; var body: some View { Text("AOD") } }
struct HistoryView: View { var demoTrend: [Double]? = nil; var body: some View { Text("History") } }
struct ZonesView: View { let zones: ZoneTable; let indicative: Bool; var body: some View { Text("Zones") } }
struct FirstRunView: View { let profiles: ProfileStore; let trainer: any TrainerLink; var health: HealthProfileReader? = nil; var editing = false; var body: some View { Text("First run") } }
struct LaunchView: View { let trainer: any TrainerLink; var body: some View { Text("Launch") } }
struct SummaryView: View { let summary: SessionSummary; let done: () -> Void; var body: some View { Text("Summary") } }
