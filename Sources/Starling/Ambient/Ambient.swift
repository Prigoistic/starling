import Foundation
import IOKit.ps
import Observation
import StarlingCore

@MainActor
@Observable
final class Ambient {
    private static let key = "ambientEffects"

    var enabled: Bool {
        didSet { UserDefaults.standard.set(enabled, forKey: Self.key) }
    }
    private var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    private var onBattery = Ambient.readOnBattery()

    var policy: AmbientPolicy {
        AmbientPolicy(enabled: enabled, lowPowerMode: lowPowerMode, onBattery: onBattery)
    }

    init() {
        enabled = UserDefaults.standard.object(forKey: Self.key) as? Bool ?? true
    }

    func start() {
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled }
        }
        let context = Unmanaged.passUnretained(self).toOpaque()
        let source = IOPSNotificationCreateRunLoopSource({ context in
            guard let context else { return }
            let ambient = Unmanaged<Ambient>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated { ambient.onBattery = Ambient.readOnBattery() }
        }, context).takeRetainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
    }

    private nonisolated static func readOnBattery() -> Bool {
        let info = IOPSCopyPowerSourcesInfo().takeRetainedValue()
        let type = IOPSGetProvidingPowerSourceType(info).takeUnretainedValue() as String
        return type == kIOPMBatteryPowerKey
    }
}
