import AVFoundation

/// 掃描結果回呼。
public protocol QRCodeScannerServiceDelegate: AnyObject {
    func scannerService(_ service: QRCodeScannerService, didDetect code: String, bounds: CGRect?)
    func scannerService(_ service: QRCodeScannerService, didFail error: QRCodeScannerService.Error)
}

/// QRCode 掃描服務，負責相機權限、Session 與 ROI 設定。
public final class QRCodeScannerService: NSObject {
    public enum Error: Swift.Error {
        case cameraUnavailable
        case configurationFailed
    }

    public weak var delegate: QRCodeScannerServiceDelegate?

    private let sessionQueue = DispatchQueue(label: "com.qrcodefeature.scanner.session")
    private var captureSession: AVCaptureSession?
    private var metadataOutput: AVCaptureMetadataOutput?
    private(set) var isSessionConfigured = false

    public private(set) var previewLayer: AVCaptureVideoPreviewLayer?

    public override init() {
        super.init()
    }

    private func notifyFailure(_ error: Error) {
        delegate?.scannerService(self, didFail: error)
    }

    /// 申請相機權限。
    @MainActor
    public func requestCameraPermission(completion: @escaping @MainActor (Bool) -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        QRCodeLogger.log("Camera permission status: \(status.rawValue)")
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                QRCodeLogger.log("Camera permission requested, granted: \(granted)")
                DispatchQueue.main.async { completion(granted) }
            }
        case .denied, .restricted:
            QRCodeLogger.log("Camera permission denied/restricted")
            completion(false)
        @unknown default:
            QRCodeLogger.log("Camera permission unknown status")
            completion(false)
        }
    }

    public func configureSession() throws {
        guard isSessionConfigured == false else {
            QRCodeLogger.log("configureSession skipped; already configured")
            return
        }
        guard let videoDevice = AVCaptureDevice.default(for: .video) else {
            QRCodeLogger.log("No video device available")
            notifyFailure(.cameraUnavailable)
            throw Error.cameraUnavailable
        }

        QRCodeLogger.log("Configuring capture session")
        let session = AVCaptureSession()
        // 優先使用 high，提升複雜 QRCode（例如含 Logo）的辨識穩定度。
        if session.canSetSessionPreset(.high) {
            session.sessionPreset = .high
        }
        session.beginConfiguration()

        do {
            let input = try AVCaptureDeviceInput(device: videoDevice)
            guard session.canAddInput(input) else { throw Error.configurationFailed }
            session.addInput(input)
            applyPreferredDeviceConfiguration(on: videoDevice)
        } catch {
            notifyFailure(.configurationFailed)
            throw Error.configurationFailed
        }

        let metadataOutput = AVCaptureMetadataOutput()
        guard session.canAddOutput(metadataOutput) else {
            notifyFailure(.configurationFailed)
            throw Error.configurationFailed
        }
        session.addOutput(metadataOutput)
        metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
        metadataOutput.metadataObjectTypes = [.qr]

        session.commitConfiguration()
        captureSession = session
        self.metadataOutput = metadataOutput
        isSessionConfigured = true

        let previewLayer = AVCaptureVideoPreviewLayer(session: session)
        previewLayer.videoGravity = .resizeAspectFill
        self.previewLayer = previewLayer
        QRCodeLogger.log("Capture session configured successfully")
    }

    private func applyPreferredDeviceConfiguration(on device: AVCaptureDevice) {
        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }

            if device.isFocusModeSupported(.continuousAutoFocus) {
                device.focusMode = .continuousAutoFocus
            }
            if device.isExposureModeSupported(.continuousAutoExposure) {
                device.exposureMode = .continuousAutoExposure
            }
            if device.isSmoothAutoFocusSupported {
                device.isSmoothAutoFocusEnabled = true
            }
            QRCodeLogger.log("Applied camera focus/exposure configuration")
        } catch {
            QRCodeLogger.log("Apply camera device configuration failed: \(error)")
        }
    }

    public func startRunning() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.captureSession, session.isRunning == false else { return }
            QRCodeLogger.log("Capture session startRunning")
            session.startRunning()
        }
    }

    public func stopRunning() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.captureSession, session.isRunning else { return }
            QRCodeLogger.log("Capture session stopRunning")
            session.stopRunning()
        }
    }

    /// 更新 QRCode 實際偵測區（ROI）。
    ///
    /// - Parameter focusRect: 需使用 previewLayer 同座標系的矩形。
    public func updateRegionOfInterest(using focusRect: CGRect) {
        guard
            let metadataOutput,
            let previewLayer = previewLayer
        else { return }
        let converted = previewLayer.metadataOutputRectConverted(fromLayerRect: focusRect)
        metadataOutput.rectOfInterest = converted
        QRCodeLogger.log("Updated ROI: \(converted)")
    }

}

extension QRCodeScannerService: AVCaptureMetadataOutputObjectsDelegate {
    public func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard let object = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              object.type == .qr,
              let value = object.stringValue else {
            return
        }
        let transformed = previewLayer?.transformedMetadataObject(for: object)
        QRCodeLogger.log("Detected QR value length: \(value.count)")
        delegate?.scannerService(self, didDetect: value, bounds: transformed?.bounds)
    }
}
