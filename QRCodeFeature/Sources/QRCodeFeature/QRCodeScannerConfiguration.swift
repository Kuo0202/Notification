import UIKit

/// 掃描框視覺樣式設定。
public struct QRCodeScanFrameStyle: Equatable {
    /// 掃描框外遮罩顏色。
    public var overlayColor: UIColor
    /// 掃描框外遮罩透明度，範圍建議為 0...1。
    public var overlayAlpha: CGFloat
    /// 四角線條顏色。
    public var cornerColor: UIColor
    /// 每個角落單邊長度（L 形的橫邊與直邊長度）。
    public var cornerLength: CGFloat
    /// 四角線條粗細。
    public var cornerWidth: CGFloat
    /// 四角轉角圓角半徑。
    public var cornerRadius: CGFloat
    /// 以比例計算焦點區邊長（僅在未指定明確 focusRect 時生效，預設 1 代表使用整個掃描框）。
    public var focusSideLengthRatio: CGFloat

    public init(
        overlayColor: UIColor = .black,
        overlayAlpha: CGFloat = 0.5,
        cornerColor: UIColor = .green,
        cornerLength: CGFloat = 40,
        cornerWidth: CGFloat = 8,
        cornerRadius: CGFloat = 8,
        focusSideLengthRatio: CGFloat = 1
    ) {
        self.overlayColor = overlayColor
        self.overlayAlpha = overlayAlpha
        self.cornerColor = cornerColor
        self.cornerLength = cornerLength
        self.cornerWidth = cornerWidth
        self.cornerRadius = cornerRadius
        self.focusSideLengthRatio = max(0.2, min(focusSideLengthRatio, 1))
    }

    /// 預設掃描框樣式（40x40、線寬 8、轉角 8）。
    public static var `default`: QRCodeScanFrameStyle {
        QRCodeScanFrameStyle()
    }
}
