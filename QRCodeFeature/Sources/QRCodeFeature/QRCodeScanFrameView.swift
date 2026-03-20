import UIKit

public final class QRCodeScanFrameView: UIView {
    public var style: QRCodeScanFrameStyle {
        didSet { setNeedsLayout() }
    }

    private let maskLayer = CAShapeLayer()
    private var cornerViews: [UIView] = []

    public init(style: QRCodeScanFrameStyle = .default) {
        self.style = style
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
        layer.addSublayer(maskLayer)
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

    public var focusRect: CGRect {
        let length = min(bounds.width, bounds.height) * style.focusSideLengthRatio
        let origin = CGPoint(x: (bounds.width - length) / 2, y: (bounds.height - length) / 2)
        return CGRect(origin: origin, size: CGSize(width: length, height: length))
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
        if cornerViews.isEmpty {
            cornerViews = (0..<8).map { _ in makeCornerView() }
            cornerViews.forEach(addSubview)
        }

        let rect = focusRect
        let cornerWidth = style.cornerWidth
        let cornerLength = style.cornerLength

        cornerViews[0].frame = CGRect(x: rect.minX, y: rect.minY, width: cornerLength, height: cornerWidth)
        cornerViews[1].frame = CGRect(x: rect.minX, y: rect.minY, width: cornerWidth, height: cornerLength)
        cornerViews[2].frame = CGRect(x: rect.maxX - cornerLength, y: rect.minY, width: cornerLength, height: cornerWidth)
        cornerViews[3].frame = CGRect(x: rect.maxX - cornerWidth, y: rect.minY, width: cornerWidth, height: cornerLength)
        cornerViews[4].frame = CGRect(x: rect.minX, y: rect.maxY - cornerWidth, width: cornerLength, height: cornerWidth)
        cornerViews[5].frame = CGRect(x: rect.minX, y: rect.maxY - cornerLength, width: cornerWidth, height: cornerLength)
        cornerViews[6].frame = CGRect(x: rect.maxX - cornerLength, y: rect.maxY - cornerWidth, width: cornerLength, height: cornerWidth)
        cornerViews[7].frame = CGRect(x: rect.maxX - cornerWidth, y: rect.maxY - cornerLength, width: cornerWidth, height: cornerLength)
    }

    private func makeCornerView() -> UIView {
        let view = UIView()
        view.backgroundColor = style.cornerColor
        view.layer.cornerRadius = style.cornerWidth / 2
        return view
    }
}
