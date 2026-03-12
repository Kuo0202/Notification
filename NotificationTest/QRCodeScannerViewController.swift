//
//  QRCodeScannerViewController.swift
//  NotificationTest
//
//  Created by TYK on 2025/10/31.
//

import AVFoundation
import CoreImage
import Photos
import SnapKit
import UIKit

class QRCodeScannerController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    // MARK: - UI Components

    private let scannerView: UIView = {
        let view = UIView()
        view.backgroundColor = .black
        return view
    }()

    private let infoView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        return view
    }()

    private let hollowedView: UIView = {
        let view = UIView()
        view.backgroundColor = .clear
        return view
    }()

    private let scannerPlaceholderView: UIView = {
        let view = UIView()
        view.backgroundColor = .clear
        return view
    }()

    private lazy var controlsStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 24
        return stack
    }()

    private lazy var albumButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.image = UIImage(systemName: "photo.on.rectangle")
        configuration.baseForegroundColor = .white
        configuration.baseBackgroundColor = UIColor.black.withAlphaComponent(0.6)
        configuration.cornerStyle = .capsule
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20)

        let button = UIButton(type: .system)
        button.configuration = configuration
        button.setTitle("相簿", for: .normal)
        button.addTarget(self, action: #selector(handleAlbumAction), for: .touchUpInside)
        return button
    }()

    private lazy var generateQRButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.image = UIImage(systemName: "qrcode")
        configuration.baseForegroundColor = .white
        configuration.baseBackgroundColor = UIColor.systemGreen.withAlphaComponent(0.7)
        configuration.cornerStyle = .capsule
        configuration.contentInsets = NSDirectionalEdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20)

        let button = UIButton(type: .system)
        button.configuration = configuration
        button.setTitle("產生", for: .normal)
        button.addTarget(self, action: #selector(handleGenerateQRAction), for: .touchUpInside)
        return button
    }()

    private lazy var debugStopButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.title = "停止"
        configuration.baseBackgroundColor = UIColor.red.withAlphaComponent(0.7)
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .capsule
        let button = UIButton(type: .system)
        button.configuration = configuration
        button.addTarget(self, action: #selector(handleDebugStopAction), for: .touchUpInside)
        return button
    }()

    private lazy var debugStartButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.title = "開始"
        configuration.baseBackgroundColor = UIColor.systemBlue.withAlphaComponent(0.8)
        configuration.baseForegroundColor = .white
        configuration.cornerStyle = .capsule
        let button = UIButton(type: .system)
        button.configuration = configuration
        button.addTarget(self, action: #selector(handleDebugStartAction), for: .touchUpInside)
        return button
    }()

    private lazy var torchButton: UIButton = {
        let button = UIButton(type: .system)
        button.tintColor = .white
        button.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        button.layer.cornerRadius = 28
        button.clipsToBounds = true
        button.setImage(UIImage(systemName: "flashlight.off.fill"), for: .normal)
        button.addTarget(self, action: #selector(handleTorchToggle), for: .touchUpInside)
        return button
    }()

    // MARK: - Properties

    private(set) var captureSession: AVCaptureSession?
    private var videoPreviewLayer: AVCaptureVideoPreviewLayer?
    private var qrCodeFrameView: UIView!
    private var isPermissionGiven = false
    private var isTorchOn = false
    private let scanFrameSize: CGFloat = 270
    private let cornerLength: CGFloat = 30
    private let cornerWidth: CGFloat = 4
    private let sessionQueue = DispatchQueue(label: "com.notificationtest.qrcode.session")
    private var isSessionConfigured = false

    var isScanning: Bool {
        captureSession?.isRunning ?? false
    }

    var hasCameraPermission: Bool {
        isPermissionGiven
    }

    // MARK: - Lifecycle

    deinit {
        self.captureSession = nil
        Debug.log("[Scanner] deinit, capture session released")
    }

    override func viewDidLoad() {
        super.viewDidLoad()

        setupUI()
        initialSetup()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)

//        DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
//            UIScreen.main.brightness = CGFloat(1.0)
//        }

        Debug.log("[Scanner] viewWillAppear, checking permission")
        checkCameraPermissionIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)

        Debug.log("[Scanner] viewWillDisappear, stopping scan")
        stopScanning()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()

        if videoPreviewLayer != nil {
            videoPreviewLayer?.frame = scannerView.bounds
        }

//        infoView.applyGradient(colours: [UIColor(hex: "#292929"), UIColor(hex: "#191919")], isVertical: true)
    }

    // MARK: - UI Setup

    private func setupUI() {
        view.backgroundColor = .black

        // Add scanner view (full screen)
        view.addSubview(scannerView)
        scannerView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        // Add info view at bottom
        view.addSubview(infoView)
        infoView.snp.makeConstraints { make in
            make.left.right.bottom.equalToSuperview()
            make.height.equalTo(100)
        }
        view.bringSubviewToFront(infoView)

        infoView.addSubview(controlsStackView)
        controlsStackView.snp.makeConstraints { make in
            make.center.equalToSuperview()
        }
        controlsStackView.addArrangedSubview(albumButton)
        controlsStackView.addArrangedSubview(generateQRButton)
        controlsStackView.addArrangedSubview(torchButton)
        controlsStackView.addArrangedSubview(debugStopButton)
        controlsStackView.addArrangedSubview(debugStartButton)
        torchButton.snp.makeConstraints { make in
            make.width.height.equalTo(56)
        }
    }

    private func initialSetup() {
        navigationController?.navigationBar.barStyle = .black

        let cancelButton = UIBarButtonItem(title: "取消", style: .done, target: self, action: #selector(handleCancelAction))
        cancelButton.tintColor = .white
        navigationItem.rightBarButtonItem = cancelButton
    }

    private func setupScanFrame() {
        // Add hollowed view with mask
        scannerView.addSubview(hollowedView)
        hollowedView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }

        let hollowedLayer = CAShapeLayer()
        let focusRect = CGRect(
            x: (scannerView.bounds.width - scanFrameSize) / 2,
            y: (scannerView.bounds.height - scanFrameSize) / 2,
            width: scanFrameSize,
            height: scanFrameSize
        )

        let holePath = UIBezierPath(roundedRect: focusRect, cornerRadius: 12)
        let externalPath = UIBezierPath(rect: hollowedView.bounds).reversing()
        holePath.append(externalPath)
        holePath.usesEvenOddFillRule = true

        hollowedLayer.path = holePath.cgPath
        hollowedLayer.fillColor = UIColor.black.cgColor
        hollowedLayer.opacity = 0.5
        hollowedView.layer.addSublayer(hollowedLayer)

        // Add scan frame with corner borders
        scannerView.addSubview(scannerPlaceholderView)
        scannerPlaceholderView.snp.makeConstraints { make in
            make.center.equalToSuperview()
            make.width.height.equalTo(scanFrameSize)
        }

        // Add four corner borders
        addCornerBorders(to: scannerPlaceholderView)

        scannerView.bringSubviewToFront(scannerPlaceholderView)

        // Setup QR code frame view
        qrCodeFrameView = UIView()
        qrCodeFrameView.frame = scannerPlaceholderView.frame
    }

    private func addCornerBorders(to view: UIView) {
        let cornerColor = UIColor.green

        // Top-Left Corner
        let topLeftHorizontal = createCornerLine()
        view.addSubview(topLeftHorizontal)
        topLeftHorizontal.snp.makeConstraints { make in
            make.left.top.equalToSuperview()
            make.width.equalTo(cornerLength)
            make.height.equalTo(cornerWidth)
        }
        topLeftHorizontal.backgroundColor = cornerColor

        let topLeftVertical = createCornerLine()
        view.addSubview(topLeftVertical)
        topLeftVertical.snp.makeConstraints { make in
            make.left.top.equalToSuperview()
            make.width.equalTo(cornerWidth)
            make.height.equalTo(cornerLength)
        }
        topLeftVertical.backgroundColor = cornerColor

        // Top-Right Corner
        let topRightHorizontal = createCornerLine()
        view.addSubview(topRightHorizontal)
        topRightHorizontal.snp.makeConstraints { make in
            make.right.top.equalToSuperview()
            make.width.equalTo(cornerLength)
            make.height.equalTo(cornerWidth)
        }
        topRightHorizontal.backgroundColor = cornerColor

        let topRightVertical = createCornerLine()
        view.addSubview(topRightVertical)
        topRightVertical.snp.makeConstraints { make in
            make.right.top.equalToSuperview()
            make.width.equalTo(cornerWidth)
            make.height.equalTo(cornerLength)
        }
        topRightVertical.backgroundColor = cornerColor

        // Bottom-Left Corner
        let bottomLeftHorizontal = createCornerLine()
        view.addSubview(bottomLeftHorizontal)
        bottomLeftHorizontal.snp.makeConstraints { make in
            make.left.bottom.equalToSuperview()
            make.width.equalTo(cornerLength)
            make.height.equalTo(cornerWidth)
        }
        bottomLeftHorizontal.backgroundColor = cornerColor

        let bottomLeftVertical = createCornerLine()
        view.addSubview(bottomLeftVertical)
        bottomLeftVertical.snp.makeConstraints { make in
            make.left.bottom.equalToSuperview()
            make.width.equalTo(cornerWidth)
            make.height.equalTo(cornerLength)
        }
        bottomLeftVertical.backgroundColor = cornerColor

        // Bottom-Right Corner
        let bottomRightHorizontal = createCornerLine()
        view.addSubview(bottomRightHorizontal)
        bottomRightHorizontal.snp.makeConstraints { make in
            make.right.bottom.equalToSuperview()
            make.width.equalTo(cornerLength)
            make.height.equalTo(cornerWidth)
        }
        bottomRightHorizontal.backgroundColor = cornerColor

        let bottomRightVertical = createCornerLine()
        view.addSubview(bottomRightVertical)
        bottomRightVertical.snp.makeConstraints { make in
            make.right.bottom.equalToSuperview()
            make.width.equalTo(cornerWidth)
            make.height.equalTo(cornerLength)
        }
        bottomRightVertical.backgroundColor = cornerColor
    }

    private func createCornerLine() -> UIView {
        let view = UIView()
        view.layer.cornerRadius = cornerWidth / 2
        return view
    }

    // MARK: - Camera Permission

    func checkCameraPermissionIfNeeded(completion: ((Bool) -> Void)? = nil) {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        Debug.log("[Scanner] camera auth status: \(status.rawValue)")
        switch status {
        case .authorized:
            DispatchQueue.main.async {
                self.isPermissionGiven = true
                self.setupCaptureSession()
                completion?(true)
            }

        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { success in
                DispatchQueue.main.async {
                    if success {
                        self.isPermissionGiven = true
                        self.setupCaptureSession()
                        completion?(true)
                    } else {
                        self.isPermissionGiven = false
                        self.accessDenied()
                        completion?(false)
                    }
                }
            }

        case .denied, .restricted:
            DispatchQueue.main.async {
                self.isPermissionGiven = false
                self.accessDenied()
                completion?(false)
            }

        @unknown default:
            DispatchQueue.main.async {
                self.isPermissionGiven = false
                self.accessDenied()
                completion?(false)
            }
        }
    }

    // MARK: - Capture Session Setup

    private func setupCaptureSession() {
        guard isSessionConfigured == false else {
            Debug.log("[Scanner] capture session already configured")
            return
        }
        Debug.log("[Scanner] configuring capture session")
        let captureSession = AVCaptureSession()
        self.captureSession = captureSession
        isSessionConfigured = true

        guard let videoCaptureDevice = AVCaptureDevice.default(for: .video) else { return }

        do {
            try videoCaptureDevice.lockForConfiguration()
            videoCaptureDevice.focusPointOfInterest = CGPoint(x: 0.5, y: 0.5)
            videoCaptureDevice.unlockForConfiguration()
        } catch {
//            Debug.log("Error locking configuration: \(error)")
        }

        let videoInput: AVCaptureDeviceInput
        do {
            videoInput = try AVCaptureDeviceInput(device: videoCaptureDevice)
        } catch {
            return
        }

        if captureSession.canAddInput(videoInput) {
            captureSession.addInput(videoInput)
        } else {
            failedSession()
            return
        }

        let metadataOutput = AVCaptureMetadataOutput()
        if captureSession.canAddOutput(metadataOutput) {
            captureSession.addOutput(metadataOutput)
            metadataOutput.setMetadataObjectsDelegate(self, queue: DispatchQueue.main)
            metadataOutput.metadataObjectTypes = [.qr]
        } else {
            failedSession()
            return
        }

        let videoPreviewLayer = AVCaptureVideoPreviewLayer(session: captureSession)
        videoPreviewLayer.frame = scannerView.bounds
        videoPreviewLayer.videoGravity = .resizeAspectFill
        scannerView.layer.insertSublayer(videoPreviewLayer, at: 0)
        self.videoPreviewLayer = videoPreviewLayer

        // Setup scan frame after video layer
        setupScanFrame()

        captureSession.commitConfiguration()

        // Set region of interest
        DispatchQueue.main.async {
            let focusRect = CGRect(
                x: (self.scannerView.bounds.width - self.scanFrameSize) / 2,
                y: (self.scannerView.bounds.height - self.scanFrameSize) / 2,
                width: self.scanFrameSize,
                height: self.scanFrameSize
            )
            if let videoPreviewLayer = self.videoPreviewLayer {
                metadataOutput.rectOfInterest = videoPreviewLayer.metadataOutputRectConverted(fromLayerRect: focusRect)
            }
        }

        startScanningIfNeeded()
    }

    private func failedSession() {
        captureSession = nil
        isSessionConfigured = false
//        AlertHelper.shared.show(
//            viewController: self,
//            title: "您的裝置不支援QRCode掃描，請使用其他裝置，謝謝",
//            message: nil,
//            activeTitle: "確定",
//            activeAction: {}
//        )
    }

    func startScanningIfNeeded() {
        guard isPermissionGiven else {
            Debug.log("[Scanner] start requested but permission not granted")
            return
        }
        if captureSession == nil {
            setupCaptureSession()
        }

        guard captureSession?.isRunning == false else {
            Debug.log("[Scanner] start ignored, session already running")
            return
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            UIScreen.main.brightness = CGFloat(1.0)
        }

        sessionQueue.async { [weak self] in
            guard let self, let session = self.captureSession, session.isRunning == false else { return }
            Debug.log("[Scanner] session startRunning")
            session.startRunning()
        }
    }

    func stopScanning() {
        sessionQueue.async { [weak self] in
            guard let self, let session = self.captureSession, session.isRunning else { return }
            Debug.log("[Scanner] session stopRunning")
            session.stopRunning()
        }

        if isTorchOn {
            DispatchQueue.main.async { [weak self] in
                self?.setTorch(isOn: false)
            }
        }
    }

    private func accessDenied() {
        captureSession = nil
        isSessionConfigured = false
//        AlertHelper.shared.show(
//            viewController: self,
//            title: "無法取得權限使用您的相機，請至設定頁確認裝置相機設定，謝謝",
//            message: nil,
//            activeTitle: "確定",
//            activeAction: {}
//        )
    }

    // MARK: - Actions

    @objc private func handleCancelAction() {
        dismiss(animated: false)
    }

    @objc private func handleTorchToggle() {
        setTorch(isOn: !isTorchOn)
    }

    @objc private func handleAlbumAction() {
        Debug.log("[Scanner] open album -> pause scanning")
        stopScanning()
        checkPhotoLibraryPermission()
    }

    @objc private func handleGenerateQRAction() {
        presentQRCodeInputAlert()
    }

    @objc private func handleDebugStopAction() {
        Debug.log("[Scanner] debug stop button tapped")
        stopScanning()
    }

    @objc private func handleDebugStartAction() {
        Debug.log("[Scanner] debug start button tapped")
        if hasCameraPermission {
            startScanningIfNeeded()
        } else {
            checkCameraPermissionIfNeeded { [weak self] granted in
                guard granted else { return }
                self?.startScanningIfNeeded()
            }
        }
    }

    private func resetQRCodeFrameView() {
        qrCodeFrameView.frame = CGRect.zero
        qrCodeFrameView.removeFromSuperview()
    }

    private func setTorch(isOn: Bool) {
        guard let device = AVCaptureDevice.default(for: .video), device.hasTorch else { return }

        do {
            try device.lockForConfiguration()
            defer { device.unlockForConfiguration() }

            if isOn {
                try device.setTorchModeOn(level: AVCaptureDevice.maxAvailableTorchLevel)
            } else {
                device.torchMode = .off
            }

            isTorchOn = isOn
            updateTorchButtonImage()
        } catch {
            Debug.log("Torch configuration failed: \(error.localizedDescription)")
        }
    }

    private func updateTorchButtonImage() {
        let imageName = isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill"
        torchButton.setImage(UIImage(systemName: imageName), for: .normal)
    }

    private func checkPhotoLibraryPermission() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)

        switch status {
        case .authorized, .limited:
            presentImagePicker()
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
                DispatchQueue.main.async {
                    if newStatus == .authorized || newStatus == .limited {
                        self?.presentImagePicker()
                    } else {
                        self?.showPermissionAlert(message: "請至設定允許取用相簿")
                        self?.startScanningIfNeeded()
                    }
                }
            }
        case .denied, .restricted:
            showPermissionAlert(message: "無法取用相簿，請至設定中開啟權限")
            startScanningIfNeeded()
        @unknown default:
            startScanningIfNeeded()
        }
    }

    private func presentImagePicker() {
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = .photoLibrary
        picker.modalPresentationStyle = .fullScreen
        present(picker, animated: true)
    }

    private func detectQRCode(from image: UIImage) -> String? {
        guard let ciImage = CIImage(image: image) else { return nil }
        let detector = CIDetector(
            ofType: CIDetectorTypeQRCode,
            context: nil,
            options: [CIDetectorAccuracy: CIDetectorAccuracyHigh]
        )

        let features = detector?.features(in: ciImage) ?? []
        return (features.first as? CIQRCodeFeature)?.messageString
    }

    private func showPermissionAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default))
        present(alert, animated: true)
    }

    private func handleAlbumPick(with image: UIImage?) {
        guard let image = image, let qrValue = detectQRCode(from: image) else {
            showPermissionAlert(message: "未偵測到QRCode，請重新選擇")
            startScanningIfNeeded()
            return
        }

        checkQRCodeUrl(scanResultUrl: qrValue)
    }

    private func presentQRCodeInputAlert() {
        let alert = UIAlertController(title: "輸入QRCode內容", message: nil, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.placeholder = "請輸入要轉成QRCode的文字"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "產生", style: .default, handler: { [weak self] _ in
            guard let self = self,
                  let text = alert.textFields?.first?.text,
                  text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false,
                  let image = self.generateQRCodeImage(from: text)
            else {
                self?.showPermissionAlert(message: "內容不可為空")
                return
            }
            let viewController = QRCodeGeneratedViewController(qrText: text, qrImage: image)
            if let navigationController = self.navigationController {
                navigationController.pushViewController(viewController, animated: true)
            } else {
                self.present(viewController, animated: true)
            }
        }))

        present(alert, animated: true)
    }

    private func generateQRCodeImage(from text: String) -> UIImage? {
        return QRCodeGeneratedViewController.generateQRCodeImage(from: text)
    }

    private func checkQRCodeUrl(scanResultUrl: String) {
        let trimmedText = scanResultUrl.trimmingCharacters(in: .whitespacesAndNewlines)

        guard trimmedText.isEmpty == false else {
            presentScanResultAlert(title: "掃描結果", message: "未偵測到有效內容")
            return
        }

        if let url = URL(string: trimmedText), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            presentURLAlert(url: url)
        } else {
            presentScanResultAlert(title: "掃描結果", message: "QRCode 結果為：\n\(trimmedText)")
        }
    }

    private func presentScanResultAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default) { _ in
            self.resetQRCodeFrameView()
            self.startScanningIfNeeded()
        })
        present(alert, animated: true)
    }

    private func presentURLAlert(url: URL) {
        let alert = UIAlertController(title: "掃描到連結", message: url.absoluteString, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
            self.resetQRCodeFrameView()
            self.startScanningIfNeeded()
        })
        alert.addAction(UIAlertAction(title: "開啟", style: .default) { _ in
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            self.resetQRCodeFrameView()
            self.startScanningIfNeeded()
        })
        present(alert, animated: true)
    }
}

// MARK: - AVCaptureMetadataOutputObjectsDelegate

extension QRCodeScannerController: AVCaptureMetadataOutputObjectsDelegate {
    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard metadataObjects.count != 0 else {
            qrCodeFrameView?.frame = CGRect.zero
            return
        }

        let metadataObj = metadataObjects[0] as! AVMetadataMachineReadableCodeObject

        if metadataObj.type == .qr {
            Debug.log("[Scanner] detected QR: \(metadataObj.stringValue ?? "")")
            AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))

            scannerView.addSubview(qrCodeFrameView)
            scannerView.bringSubviewToFront(qrCodeFrameView)

            let barCodeObject = videoPreviewLayer?.transformedMetadataObject(for: metadataObj)
            qrCodeFrameView.frame = barCodeObject!.bounds
            qrCodeFrameView.layer.borderColor = UIColor.purple.cgColor
            qrCodeFrameView.layer.borderWidth = 5
            qrCodeFrameView.layer.cornerRadius = 12

            sessionQueue.async { [weak self] in
                guard let self, let session = self.captureSession, session.isRunning else { return }
                session.stopRunning()
            }

            let scanResultUrl = metadataObj.stringValue ?? ""

            checkQRCodeUrl(scanResultUrl: scanResultUrl)
        }
    }
}

// MARK: - UIImagePickerControllerDelegate

extension QRCodeScannerController {
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true) {
            self.startScanningIfNeeded()
        }
    }

    func imagePickerController(
        _ picker: UIImagePickerController,
        didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
    ) {
        let image = (info[.editedImage] ?? info[.originalImage]) as? UIImage

        picker.dismiss(animated: true) {
            self.handleAlbumPick(with: image)
        }
    }
}

extension UIView {
    func applyGradient(colours: [UIColor]) -> CAGradientLayer {
        return applyGradient(colours: colours, isVertical: true)
    }

    @discardableResult
    func applyGradient(colours: [UIColor], isVertical: Bool) -> CAGradientLayer {
        layer.sublayers?.compactMap { $0 as? CAGradientLayer }.forEach { layer in layer.removeFromSuperlayer() }

        let gradient = CAGradientLayer()
        gradient.frame = bounds
        gradient.colors = colours.map { $0.cgColor }
        if isVertical {
            gradient.locations = [0.0, 0.5, 1.0]
        } else {
            gradient.startPoint = CGPoint(x: 0.0, y: 0.5)
            gradient.endPoint = CGPoint(x: 1.0, y: 0.5)
        }
        layer.insertSublayer(gradient, at: 0)
        return gradient
    }
}

enum Debug {
    static func log<T>(_ message: T, file: String = #file, function: String = #function, line: Int = #line) {
        #if DEBUG
        print("\(file.components(separatedBy: "/").last!) L.\(line) \(function)> \(message)")
        #endif
    }
}
