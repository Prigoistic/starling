import CoreGraphics

public struct NotchLayout: Equatable, Sendable {
    public var notchWidth: CGFloat
    public var notchHeight: CGFloat
    public var hasHardwareNotch: Bool

    public static let fallbackSize = CGSize(width: 190, height: 32)
    public static let expandedWidth: CGFloat = 440
    public static let expandedContentHeight: CGFloat = 132

    public init(notchWidth: CGFloat, notchHeight: CGFloat, hasHardwareNotch: Bool) {
        self.notchWidth = notchWidth
        self.notchHeight = notchHeight
        self.hasHardwareNotch = hasHardwareNotch
    }

    public init(screenWidth: CGFloat, leftAuxWidth: CGFloat?, rightAuxWidth: CGFloat?, safeTop: CGFloat, menuBarHeight: CGFloat) {
        if let left = leftAuxWidth, let right = rightAuxWidth, safeTop > 0 {
            self.init(notchWidth: screenWidth - left - right, notchHeight: safeTop, hasHardwareNotch: true)
        } else {
            self.init(notchWidth: Self.fallbackSize.width, notchHeight: max(menuBarHeight, Self.fallbackSize.height), hasHardwareNotch: false)
        }
    }

    public var wingWidth: CGFloat { notchHeight + 14 }
    public static let idleWingWidth: CGFloat = 40

    public var idleSize: CGSize {
        CGSize(width: notchWidth + 2 * Self.idleWingWidth, height: notchHeight)
    }

    public static let agentWingWidth: CGFloat = 84

    public var agentCompactSize: CGSize {
        CGSize(width: notchWidth + 2 * Self.agentWingWidth, height: notchHeight)
    }

    public var compactSize: CGSize {
        CGSize(width: notchWidth + 2 * wingWidth, height: notchHeight)
    }

    public static let searchWidth: CGFloat = 520
    public static let searchRowHeight: CGFloat = 44

    public func searchSize(rows: Int) -> CGSize {
        CGSize(width: max(Self.searchWidth, compactSize.width),
               height: notchHeight + 52 + CGFloat(min(rows, RaphaelSearch.resultLimit)) * Self.searchRowHeight + 16)
    }

    public var expandedSize: CGSize {
        CGSize(width: max(Self.expandedWidth, compactSize.width), height: notchHeight + Self.expandedContentHeight)
    }

    public func frame(for size: CGSize, screenFrame: CGRect) -> CGRect {
        CGRect(x: screenFrame.midX - size.width / 2, y: screenFrame.maxY - size.height, width: size.width, height: size.height)
    }
}
