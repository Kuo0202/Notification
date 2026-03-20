# QRCodeFeature

純 UIKit、無第三方 UI 依賴的 QRCode 功能模組。套件聚焦「功能」本身：提供掃描服務、影像產生/解碼工具與僅包含四個角落的掃描框 View，讓每個 App 都能打造自家風格的 UI。

## 功能特色
- ✅ **相機掃描核心 (`QRCodeScannerService`)**：管理 AVCaptureSession、相機權限、啟動/停止，以及 QRCode 偵測結果與邊界資訊。
- ✅ **影像工具 (`QRCodeImageProcessor`)**：一行產生 QR 圖，或從 `UIImage` 解析出內嵌文字/URL。
- ✅ **唯一 UI 元件 (`QRCodeScanFrameView`)**：只畫出四個角與遮罩，方便放在任意自訂畫面上。
- ✅ **iOS 12+ 相容**：僅使用 UIKit / AVFoundation，無需 SnapKit 或其他第三方。

## 系統需求
- iOS 12.0 以上
- Xcode 16（Swift 6.2 toolchain）

## 安裝
1. 在 Xcode 選擇 **File > Add Packages...**。
2. 點選左下角 **Add Local...**，選取此專案的 `QRCodeFeature` 資料夾。
3. 在對話框勾選要連結的 target，按下 **Add Package**。
4. 在需要的檔案 `import QRCodeFeature`。

## 快速開始
### 1. 以自訂 UI 建立掃描功能
```swift
import QRCodeFeature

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
            try? self.scannerService.configureSession()
            if let layer = self.scannerService.previewLayer {
                self.previewView.layer.insertSublayer(layer, at: 0)
                layer.frame = self.previewView.bounds
            }
            self.scannerService.updateRegionOfInterest(using: self.scanFrameView.focusRect)
            self.scannerService.startRunning()
        }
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

### 2. 產生 / 解碼 QRCode 影像
```swift
import QRCodeFeature

let qrImage = QRCodeImageProcessor.generateImage(from: "付款編號 123456")
if let decoded = QRCodeImageProcessor.decode(from: someUIImage) {
    print("照片中的內容：", decoded)
}
```

## 重要型別一覽
| 型別 | 用途 |
| --- | --- |
| `QRCodeScannerService` | 建立/管理 `AVCaptureSession`，提供權限申請、啟動/停止與掃描結果回調。 |
| `QRCodeScannerServiceDelegate` | 接收掃描出的字串與轉換後的 `bounds`，並取得錯誤狀態。 |
| `QRCodeScanFrameStyle` | 定義掃描框遮罩顏色、角落長度/粗細/圓角與聚焦區域比例。 |
| `QRCodeScanFrameView` | 僅包含四個角與遮罩的 View，可放在自訂掃描畫面中並透過 `focusRect` 設定 ROI。 |
| `QRCodeImageProcessor` | `generateImage(from:scale:)` 產生 QR 圖、`decode(from:)` 從 `UIImage` 解析文字。 |

## 權限與相容性
- 相機：使用 `requestCameraPermission` 取得授權後再呼叫 `configureSession`。若未授權可導向設定頁。
- 相簿：套件不直接開啟相簿，但可搭配 `UIImagePickerController`，再用 `QRCodeImageProcessor.decode` 解析。
- SF Symbols：模組本身不帶任何按鈕或圖示；若在自訂 UI 使用 SF Symbols，請自行判斷 iOS 13 以上，iOS 12 可改顯示文字/自訂圖片。

## 版本規劃
- **v0.x**：API 仍可能調整，建議以固定 commit 追蹤。
- 未來規畫：
  - SwiftUI wrapper（`UIViewControllerRepresentable`）。
  - 更多錯誤回報（例如聚焦/曝光）。
  - 單元測試覆蓋率提升。

## 貢獻指南
1. Fork 或在本地建立分支。
2. 執行 `swift test`（目前為空，但可確保專案可建置）。
3. 提交 PR 時說明變更內容與測試方式。

## 授權
此套件隨專案發佈；若要單獨釋出，可在此補上授權條款。
