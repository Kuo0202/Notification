import UIKit

/// 掃描框視覺元件（遮罩 + 四角）。
public final class QRCodeScanFrameView: UIView {
    /// 掃描框樣式。
    public var style: QRCodeScanFrameStyle {
        didSet {
            QRCodeLogger.log("Scan frame style updated")
            setNeedsLayout()
        }
    }

    private let maskLayer = CAShapeLayer()
    private var cornerLayers: [CAShapeLayer] = []
    private var explicitFocusRect: CGRect?

    public init(style: QRCodeScanFrameStyle = .default) {
        self.style = style
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.addSublayer(maskLayer)
        QRCodeLogger.log("Scan frame view initialized")
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override func layoutSubviews() {
        super.layoutSubviews()
        layoutMask()
        layoutCorners()
    }

    /// 目前掃描焦點區（同時作為可視掃描框區域）。
    ///
    /// - 若有呼叫 `setFocusRect(_:)`，優先採用外部指定矩形。
    /// - 若未指定，則以 `focusSideLengthRatio` 產生置中正方形。
    public var focusRect: CGRect {
        if let rect = explicitFocusRect {
            let normalized = rect.standardized
            let clipped = normalized.intersection(bounds)
            if clipped.isNull == false, clipped.isEmpty == false {
                return clipped
            }
        }
        let length = min(bounds.width, bounds.height) * style.focusSideLengthRatio
        let origin = CGPoint(x: (bounds.width - length) / 2, y: (bounds.height - length) / 2)
        return CGRect(origin: origin, size: CGSize(width: length, height: length))
    }

    /// 指定掃描焦點區。
    ///
    /// 傳入 `nil` 可恢復比例模式（使用 `focusSideLengthRatio` 自動計算）。
    public func setFocusRect(_ rect: CGRect?) {
        explicitFocusRect = rect
        setNeedsLayout()
    }

    private func layoutMask() {
        let rect = focusRect
        let holePath = UIBezierPath(roundedRect: rect, cornerRadius: style.cornerRadius)
        let outerPath = UIBezierPath(rect: bounds).reversing()
        holePath.append(outerPath)
        holePath.usesEvenOddFillRule = true

        maskLayer.frame = bounds
        maskLayer.path = holePath.cgPath
        maskLayer.fillRule = .evenOdd
        maskLayer.fillColor = style.overlayColor.withAlphaComponent(style.overlayAlpha).cgColor
    }

    private func layoutCorners() {
        if cornerLayers.isEmpty {
            cornerLayers = (0..<4).map { _ in makeCornerLayer() }
            cornerLayers.forEach { layer.addSublayer($0) }
        }

        let rect = focusRect
        let cornerLength = style.cornerLength
        let bendRadius = max(0, min(style.cornerRadius, cornerLength))

        let paths = [
            makeCornerPath(
                start: CGPoint(x: rect.minX, y: rect.minY + cornerLength),
                corner: CGPoint(x: rect.minX, y: rect.minY),
                end: CGPoint(x: rect.minX + cornerLength, y: rect.minY),
                radius: bendRadius
            ),
            makeCornerPath(
                start: CGPoint(x: rect.maxX - cornerLength, y: rect.minY),
                corner: CGPoint(x: rect.maxX, y: rect.minY),
                end: CGPoint(x: rect.maxX, y: rect.minY + cornerLength),
                radius: bendRadius
            ),
            makeCornerPath(
                start: CGPoint(x: rect.minX, y: rect.maxY - cornerLength),
                corner: CGPoint(x: rect.minX, y: rect.maxY),
                end: CGPoint(x: rect.minX + cornerLength, y: rect.maxY),
                radius: bendRadius
            ),
            makeCornerPath(
                start: CGPoint(x: rect.maxX - cornerLength, y: rect.maxY),
                corner: CGPoint(x: rect.maxX, y: rect.maxY),
                end: CGPoint(x: rect.maxX, y: rect.maxY - cornerLength),
                radius: bendRadius
            )
        ]

        for (index, cornerLayer) in cornerLayers.enumerated() {
            cornerLayer.frame = bounds
            cornerLayer.path = paths[index]
            cornerLayer.strokeColor = style.cornerColor.cgColor
            cornerLayer.lineWidth = style.cornerWidth
        }
    }

    private func makeCornerLayer() -> CAShapeLayer {
        let layer = CAShapeLayer()
        layer.fillColor = UIColor.clear.cgColor
        layer.lineCap = .round
        layer.lineJoin = .round
        return layer
    }

    private func makeCornerPath(start: CGPoint, corner: CGPoint, end: CGPoint, radius: CGFloat) -> CGPath {
        let path = CGMutablePath()
        path.move(to: start)
        if radius > 0 {
            path.addArc(tangent1End: corner, tangent2End: end, radius: radius)
        } else {
            path.addLine(to: corner)
        }
        path.addLine(to: end)
        return path.copy() ?? path
    }
}
