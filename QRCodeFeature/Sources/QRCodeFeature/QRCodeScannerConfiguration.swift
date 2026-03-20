import UIKit

public struct QRCodeScanFrameStyle: Equatable {
    public var overlayColor: UIColor
    public var overlayAlpha: CGFloat
    public var cornerColor: UIColor
    public var cornerLength: CGFloat
    public var cornerWidth: CGFloat
    public var cornerRadius: CGFloat
    public var focusSideLengthRatio: CGFloat

    public init(
        overlayColor: UIColor = .black,
        overlayAlpha: CGFloat = 0.5,
        cornerColor: UIColor = .green,
        cornerLength: CGFloat = 30,
        cornerWidth: CGFloat = 4,
        cornerRadius: CGFloat = 12,
        focusSideLengthRatio: CGFloat = 0.6
    ) {
        self.overlayColor = overlayColor
        self.overlayAlpha = overlayAlpha
        self.cornerColor = cornerColor
        self.cornerLength = cornerLength
        self.cornerWidth = cornerWidth
        self.cornerRadius = cornerRadius
        self.focusSideLengthRatio = max(0.2, min(focusSideLengthRatio, 0.9))
    }

    public static var `default`: QRCodeScanFrameStyle {
        QRCodeScanFrameStyle()
    }
}
