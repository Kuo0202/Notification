import Foundation

enum Debug {
    static func log<T>(_ message: T, file: String = #file, function: String = #function, line: Int = #line) {
        #if DEBUG
        let filename = (file as NSString).lastPathComponent
        print("\(filename) L.\(line) \(function)> \(message)")
        #endif
    }
}
