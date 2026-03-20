import AVFoundation

public protocol QRCodeScannerServiceDelegate: AnyObject {
    func scannerService(_ service: QRCodeScannerService, didDetect code: String, bounds: CGRect?)
    func scannerService(_ service: QRCodeScannerService, didFail error: QRCodeScannerService.Error)
}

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

    public func requestCameraPermission(completion: @escaping (Bool) -> Void) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        switch status {
        case .authorized:
            completion(true)
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                DispatchQueue.main.async { completion(granted) }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }

    public func configureSession() throws {
        guard isSessionConfigured == false else { return }
        guard let videoDevice = AVCaptureDevice.default(for: .video) else {
            throw Error.cameraUnavailable
        }

        let session = AVCaptureSession()
        session.beginConfiguration()

        do {
            let input = try AVCaptureDeviceInput(device: videoDevice)
            guard session.canAddInput(input) else { throw Error.configurationFailed }
            session.addInput(input)
        } catch {
            throw Error.configurationFailed
        }

        let metadataOutput = AVCaptureMetadataOutput()
        guard session.canAddOutput(metadataOutput) else {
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
    }

    public func startRunning() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.captureSession, session.isRunning == false else { return }
            session.startRunning()
        }
    }

    public func stopRunning() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.captureSession, session.isRunning else { return }
            session.stopRunning()
        }
    }

    public func updateRegionOfInterest(using focusRect: CGRect) {
        guard
            let metadataOutput,
            let previewLayer = previewLayer
        else { return }
        let converted = previewLayer.metadataOutputRectConverted(fromLayerRect: focusRect)
        metadataOutput.rectOfInterest = converted
    }

    public func resetRegionOfInterest() {
        metadataOutput?.rectOfInterest = CGRect(x: 0, y: 0, width: 1, height: 1)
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
        delegate?.scannerService(self, didDetect: value, bounds: transformed?.bounds)
    }
}
