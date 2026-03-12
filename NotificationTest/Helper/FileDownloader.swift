//
//  FileDownloader.swift
//  NotificationTest
//
//  Created by TYK on 2025/1/14.
//

import Kingfisher
import PDFKit
import UIKit

class FileDownloader {
    // 下載圖片的非同步方法
    func downloadImage(imageURL: String) async throws -> UIImage {
        guard let url = URL(string: imageURL) else {
            throw URLError(.badURL)
        }
        
        let imageResource = KF.ImageResource(downloadURL: url)
        return try await withCheckedThrowingContinuation { continuation in
            KingfisherManager.shared.retrieveImage(with: imageResource) { result in
                switch result {
                case .success(let imageResult):
                    continuation.resume(returning: imageResult.image)
                case .failure(let error):
                    continuation.resume(throwing: error)
                }
            }
        }
    }
    
    // 解析 PDF base64 的非同步方法
    func decodePDFBase64(_ base64String: String) async throws -> URL {
        // 移除 base64 字串中可能包含的前綴
        var cleanBase64 = base64String
        if let range = base64String.range(of: "base64,") {
            cleanBase64 = String(base64String[range.upperBound...])
        }
        
        // 解碼 base64
        guard let pdfData = Data(base64Encoded: cleanBase64) else {
            throw NSError(domain: "FileDownloader", code: -1, userInfo: [
                NSLocalizedDescriptionKey: "無效的 base64 字串"
            ])
        }
        
        // 創建臨時檔案 URL
        let tempDir = FileManager.default.temporaryDirectory
        let tempFileURL = tempDir.appendingPathComponent(UUID().uuidString).appendingPathExtension("pdf")
        
        // 寫入檔案
        try pdfData.write(to: tempFileURL)
        return tempFileURL
    }
    
    // 使用 async/await 組合下載和分享
    func downloadAndShareFiles(imageURL: String, pdfBase64: String, viewController: UIViewController) async {
        do {
            // 同時下載圖片和解析 PDF
            async let image = downloadImage(imageURL: imageURL)
            async let pdfURL = decodePDFBase64(pdfBase64)
            
            // 等待所有任務完成
            let (downloadedImage, decodedPDFURL) = try await (image, pdfURL)
            
            // 在主線程顯示分享視窗
            await MainActor.run {
                let itemsToShare: [Any] = [downloadedImage, decodedPDFURL]
                let activityViewController = UIActivityViewController(
                    activityItems: itemsToShare,
                    applicationActivities: nil
                )
                
                // iPad 支援
                if let popover = activityViewController.popoverPresentationController {
                    popover.sourceView = viewController.view
                    popover.sourceRect = CGRect(x: viewController.view.bounds.midX,
                                                y: viewController.view.bounds.midY,
                                                width: 0,
                                                height: 0)
                    popover.permittedArrowDirections = []
                }
                
                viewController.present(activityViewController, animated: true)
            }
            
        } catch {
            print("處理檔案時發生錯誤: \(error.localizedDescription)")
        }
    }
}
