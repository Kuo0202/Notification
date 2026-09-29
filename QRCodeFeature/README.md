# QRCodeFeature

本套件為純 UIKit、無第三方 UI 依賴的 QRCode 功能模組。模組以功能層為核心，提供掃描服務、影像產生與解碼工具，以及僅包含四個角落的掃描框 View，便於各專案依需求實作自訂介面。

## 功能說明
- **相機掃描核心 (`QRCodeScannerService`)**：管理 `AVCaptureSession`、相機權限、啟動與停止流程，並回傳 QRCode 結果與邊界資訊。
- **影像工具 (`QRCodeImageProcessor`)**：產生 QRCode 影像，或自 `UIImage` 解析內嵌文字/URL。
- **掃描框元件 (`QRCodeScanFrameView`)**：僅繪製四角與遮罩，可直接整合至任意自訂掃描畫面。
- **除錯日誌 (`QRCodeLogger`)**：在 Debug 組態輸出關鍵流程紀錄（初始化、權限、掃描、ROI 更新等）。
- **平台相容性**：支援 iOS 12 以上，僅依賴 UIKit 與 AVFoundation。

## 系統需求
- iOS 12.0 以上
- `swift-tools-version: 6.2`（見 `Package.swift`）

## 安裝
1. 在 Xcode 選擇 **File > Add Packages...**。
2. 點選左下角 **Add Local...**，選取此專案的 `QRCodeFeature` 資料夾。
3. 在對話框勾選要連結的 target，按下 **Add Package**。
4. 在需要的檔案 `import QRCodeFeature`。

## 使用方式
### 1. 以自訂介面建立掃描功能
```swift
import QRCodeFeature
import UIKit

final class MyScannerViewController: UIViewController {
    private let scannerService = QRCodeScannerService()
    private let previewView = UIView()
    private let scanFrameView = QRCodeScanFrameView()

    override func viewDidLoad() {
        super.viewDidLoad()
        scannerService.delegate = self
        view.addSubview(previewView)
        previewView.frame = view.bounds
        previewView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        previewView.addSubview(scanFrameView)
        scanFrameView.frame = previewView.bounds
        scanFrameView.autoresizingMask = [.flexibleWidth, .flexibleHeight]

        scannerService.requestCameraPermission { [weak self] granted in
            guard let self, granted else { return }
            do {
                try self.scannerService.configureSession()
            } catch {
                print("初始化掃描器失敗:", error)
                return
            }
            if let layer = self.scannerService.previewLayer {
                self.previewView.layer.insertSublayer(layer, at: 0)
                layer.frame = self.previewView.bounds
            }
            self.scannerService.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        scannerService.previewLayer?.frame = previewView.bounds
        // 若掃描框不在 previewView 同一座標系，請先 convert 再更新 ROI
        let focusRect = scanFrameView.convert(scanFrameView.focusRect, to: previewView)
        scannerService.updateRegionOfInterest(using: focusRect)
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        scannerService.stopRunning()
    }
}

extension MyScannerViewController: QRCodeScannerServiceDelegate {
    func scannerService(_ service: QRCodeScannerService, didDetect code: String, bounds: CGRect?) {
        print("掃描結果：", code)
    }

    func scannerService(_ service: QRCodeScannerService, didFail error: QRCodeScannerService.Error) {
        print("掃描失敗：", error)
    }
}
```

### 2. 產生與解碼 QRCode 影像
```swift
import QRCodeFeature

let qrImage = QRCodeImageProcessor.generateImage(from: "付款編號 123456")
if let decoded = QRCodeImageProcessor.decode(from: someUIImage) {
    print("照片中的內容：", decoded)
}
```

## 偵測區域與相關設定
- `QRCodeScanFrameView.focusRect`：目前掃描框矩形，通常可視為預期偵測區。
- `QRCodeScanFrameStyle.focusSideLengthRatio`：比例模式下的焦點區邊長比例（會限制在 `0.2...1`，預設為 `1`）。
- `QRCodeScannerService.updateRegionOfInterest(using:)`：設定實際偵測區（ROI），請傳入與 `previewLayer` 同座標系的矩形。
- `QRCodeScanFrameView` 的四角標記以 `focusRect` 四個角為錨點繪製，建議用同一個矩形設定視覺框與 ROI。

### 建議對齊方式
```swift
// scanFrameView 本身就是你的可視掃描框。
// 將掃描框矩形轉到 previewLayer 座標，再更新 ROI。
let roiRect = scanFrameView.superview?.convert(scanFrameView.frame, to: previewView) ?? .zero
scannerService.updateRegionOfInterest(using: roiRect)

// 若希望提高容錯，可在業務層先外擴矩形再設定 ROI。
// let expanded = scanFrameView.frame.insetBy(dx: -padding, dy: -padding)
// let roiRect = scanFrameView.superview?.convert(expanded, to: previewView) ?? .zero
```

## 重要型別一覽
| 型別 | 用途 |
| --- | --- |
| `QRCodeScannerService` | 建立/管理 `AVCaptureSession`，提供權限申請、啟動/停止與掃描結果回調。 |
| `QRCodeScannerServiceDelegate` | 接收掃描出的字串與轉換後的 `bounds`，並取得錯誤狀態。 |
| `QRCodeScanFrameStyle` | 定義掃描框遮罩顏色、角落長度/粗細/圓角與聚焦區域比例。 |
| `QRCodeScanFrameView` | 僅包含四個角與遮罩的 View，可放在自訂掃描畫面中，預設整個掃描框即為焦點區。 |
| `QRCodeImageProcessor` | `generateImage(from:scale:)` 產生 QR 圖、`decode(from:)` 從 `UIImage` 解析文字。 |

## 權限與相容性說明
- 相機：使用 `requestCameraPermission` 取得授權後再呼叫 `configureSession`。若未授權可導向設定頁。
- 相簿：套件不直接開啟相簿，但可搭配 `UIImagePickerController`，再用 `QRCodeImageProcessor.decode` 解析。
- SF Symbols：模組本身不包含按鈕或圖示；若專案 UI 使用 SF Symbols，請於 iOS 13 以上啟用，iOS 12 建議改用文字或自訂圖片。

## 除錯日誌
- QRCodeFeature 內建 Debug 日誌，格式為：`[QRCodeFeature] 檔名:行號 函式 - 訊息`。
- Release 組態不輸出日誌。
- 常見事件包含：相機權限狀態、Session 啟停、ROI 更新、QRCode 偵測、影像產生與解碼結果。

## 版本規劃
- **v0.x**：API 仍可能調整，建議以固定 commit 追蹤。
- 未來規畫：
  - SwiftUI wrapper（`UIViewControllerRepresentable`）。
  - 更多錯誤回報（例如聚焦/曝光）。
  - 單元測試覆蓋率提升。

## 貢獻指南
1. Fork 或在本地建立分支。
2. 執行 `swift test`（目前僅有 placeholder 測試，但可先確保套件可建置）。
3. 提交 PR 時說明變更內容與測試方式。

## 授權
此套件隨專案發佈；若要單獨釋出，可在此補上授權條款。
