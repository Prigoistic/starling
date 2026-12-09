public struct AmbientPolicy: Equatable, Sendable {
    public var spill: Bool
    public var dissolve: Bool
    public var ripple: Bool
    public var idleLife: Bool

    public init(enabled: Bool, lowPowerMode: Bool, onBattery: Bool) {
        let on = enabled && !lowPowerMode
        spill = on
        dissolve = on
        ripple = on
        idleLife = on && !onBattery
    }
}
