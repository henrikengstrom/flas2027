import Foundation
import Observation
import SwiftData
import FlasCore

/// Wires the app together: profile, trainer, Health and the session engine.
@MainActor
@Observable
final class AppModel {
    let profiles: ProfileStore
    let trainer: any TrainerLink
    let health: HealthProfileReader
    let engine: SessionEngine
    let container: ModelContainer
    let simulated: Bool

    init() {
        let process = ProcessInfo.processInfo
        // The watch simulator has no Bluetooth: always simulate there.
        let simulated = process.environment["SIMULATOR_DEVICE_NAME"] != nil
            || process.arguments.contains("-FlasSimulatedTrainer")
        self.simulated = simulated
        profiles = ProfileStore()
        trainer = simulated ? SimulatedTrainer() : BluetoothTrainer()
        health = HealthProfileReader()
        do {
            container = try ModelContainer(for: SessionRecord.self)
        } catch {
            // History is a convenience; never block a ride on it.
            container = try! ModelContainer(for: SessionRecord.self, configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        }
        engine = SessionEngine(trainer: trainer, profiles: profiles, container: container, health: health, simulated: simulated)
    }
}
