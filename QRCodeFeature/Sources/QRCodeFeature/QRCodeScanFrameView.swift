import UIKit

public final class QRCodeScanFrameView: UIView {
    public var style: QRCodeScanFrameStyle {
        didSet {
            QRCodeLogger.log("Scan frame style updated")
            setNeedsLayout()
        }
    }

    private let maskLayer = CAShapeLayer()
    private let cornersLayer = CAShapeLayer()

    public init(style: QRCodeScanFrameStyle = .default) {
        self.style = style
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.addSublayer(maskLayer)
        cornersLayer.fillColor = UIColor.clear.cgColor
        cornersLayer.lineCap = .round
        cornersLayer.lineJoin = .round
        layer.addSublayer(cornersLayer)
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

    /// 目前掃描焦點區。
    public var focusRect: CGRect {
        if style.focusSideLengthRatio >= 1 {
            return bounds
        }
        let length = min(bounds.width, bounds.height) * style.focusSideLengthRatio
        let origin = CGPoint(x: (bounds.width - length) / 2, y: (bounds.height - length) / 2)
        return CGRect(origin: origin, size: CGSize(width: length, height: length))
    }

    private func layoutMask() {
        let rect = focusRect
        let holePath = UIBezierPath(rect: rect)
        let outerPath = UIBezierPath(rect: bounds).reversing()
        holePath.append(outerPath)
        holePath.usesEvenOddFillRule = true

        maskLayer.frame = bounds
        maskLayer.path = holePath.cgPath
        maskLayer.fillRule = .evenOdd
        maskLayer.fillColor = style.overlayColor.withAlphaComponent(style.overlayAlpha).cgColor
    }

    private func layoutCorners() {
        let rect = focusRect
        let side = max(1, style.cornerLength)
        let lineWidth = min(max(1, style.cornerWidth), side)
        let radius = max(0, min(style.cornerRadius, side - lineWidth / 2))

        let path = UIBezierPath()
        addTopLeftCorner(into: path, rect: rect, side: side, radius: radius)
        addTopRightCorner(into: path, rect: rect, side: side, radius: radius)
        addBottomLeftCorner(into: path, rect: rect, side: side, radius: radius)
        addBottomRightCorner(into: path, rect: rect, side: side, radius: radius)

        cornersLayer.frame = bounds
        cornersLayer.path = path.cgPath
        cornersLayer.strokeColor = style.cornerColor.cgColor
        cornersLayer.lineWidth = lineWidth
    }

    private func addTopLeftCorner(into path: UIBezierPath, rect: CGRect, side: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.minX, y: rect.minY + side))
        if radius > 0 {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
            path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.minY),
                              controlPoint: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + side, y: rect.minY))
        } else {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX + side, y: rect.minY))
        }
    }

    private func addTopRightCorner(into path: UIBezierPath, rect: CGRect, side: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.maxX - side, y: rect.minY))
        if radius > 0 {
            path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.minY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY + radius),
                              controlPoint: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + side))
        } else {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + side))
        }
    }

    private func addBottomLeftCorner(into path: UIBezierPath, rect: CGRect, side: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY - side))
        if radius > 0 {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - radius))
            path.addQuadCurve(to: CGPoint(x: rect.minX + radius, y: rect.maxY),
                              controlPoint: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + side, y: rect.maxY))
        } else {
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX + side, y: rect.maxY))
        }
    }

    private func addBottomRightCorner(into path: UIBezierPath, rect: CGRect, side: CGFloat, radius: CGFloat) {
        path.move(to: CGPoint(x: rect.maxX - side, y: rect.maxY))
        if radius > 0 {
            path.addLine(to: CGPoint(x: rect.maxX - radius, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY - radius),
                              controlPoint: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - side))
        } else {
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY - side))
        }
    }
}
