import SwiftUI
import FlasCore

// Replaced in step 4.
struct EngineScreen: View { let snapshot: SessionSnapshot; var body: some View { Text("Engine") } }
struct HistoryView: View { var demoTrend: [Double]? = nil; var body: some View { Text("History") } }
struct LaunchView: View { let trainer: any TrainerLink; var body: some View { Text("Launch") } }
struct SummaryView: View { let summary: SessionSummary; let done: () -> Void; var body: some View { Text("Summary") } }
