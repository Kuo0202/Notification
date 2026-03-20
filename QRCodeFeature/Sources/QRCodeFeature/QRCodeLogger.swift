import Foundation

enum QRCodeLogger {
    static func log(_ message: String, file: String = #file, function: String = #function, line: Int = #line) {
        #if DEBUG
        let filename = (file as NSString).lastPathComponent
        print("[QRCodeFeature] \(filename):\(line) \(function) - \(message)")
        #endif
    }
}
