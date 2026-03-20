import CoreImage
import UIKit

public enum QRCodeImageProcessor {
    private static let context = CIContext()

    public static func generateImage(from text: String, scale: CGFloat = 10) -> UIImage? {
        QRCodeLogger.log("Generating QR image, text length: \(text.count), scale: \(scale)")
        guard let data = text.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator")
        else {
            QRCodeLogger.log("Failed to create QR filter or UTF8 data")
            return nil
        }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("Q", forKey: "inputCorrectionLevel")

        guard let outputImage = filter.outputImage else {
            QRCodeLogger.log("QR filter returned no output image")
            return nil
        }
        let transformed = outputImage.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cgImage = context.createCGImage(transformed, from: transformed.extent) else {
            QRCodeLogger.log("Failed to convert CIImage to CGImage")
            return nil
        }
        QRCodeLogger.log("QR image generated successfully")
        return UIImage(cgImage: cgImage)
    }

    public static func decode(from image: UIImage) -> String? {
        guard let ciImage = CIImage(image: image) else {
            QRCodeLogger.log("Decode failed: unable to create CIImage from input image")
            return nil
        }
        let detector = CIDetector(ofType: CIDetectorTypeQRCode, context: nil, options: [CIDetectorAccuracy: CIDetectorAccuracyHigh])
        let features = detector?.features(in: ciImage) ?? []
        let message = (features.first as? CIQRCodeFeature)?.messageString
        QRCodeLogger.log("Decode finished. found: \(message != nil)")
        return message
    }
}
