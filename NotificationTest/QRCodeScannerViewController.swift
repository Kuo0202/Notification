import AVFoundation
import AudioToolbox
import Photos
import UIKit
import QRCodeFeature

final class QRCodeScannerViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    private let scannerView = UIView()
    private let infoView = UIView()
    private let controlsStackView = UIStackView()
    private let scanFrameView = QRCodeScanFrameView()
    private let scannerService = QRCodeScannerService()

    private lazy var albumButton: UIButton = makeTextButton(title: "相簿", systemImage: "photo.on.rectangle", action: #selector(handleAlbumAction))
    private lazy var generateButton: UIButton = makeTextButton(title: "產生", systemImage: "qrcode", action: #selector(handleGenerateQRAction))
    private lazy var torchButton: UIButton = makeCircularButton(title: "燈", systemImage: "flashlight.off.fill", action: #selector(handleTorchToggle))
    private lazy var debugStopButton: UIButton = makeFilledButton(title: "停止", color: UIColor.red.withAlphaComponent(0.7), action: #selector(handleDebugStopAction))
    private lazy var debugStartButton: UIButton = makeFilledButton(title: "開始", color: UIColor.blue.withAlphaComponent(0.8), action: #selector(handleDebugStartAction))

    private var qrCodeFrameView = UIView()
    private var isTorchOn = false
    private var isPermissionGranted = false

    deinit {
        Debug.log("[Scanner] deinit")
        scannerService.stopRunning()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        scannerService.delegate = self
        setupUI()
        initialSetup()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        checkCameraPermissionIfNeeded()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopScanning()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let layer = scannerService.previewLayer {
            layer.frame = scannerView.bounds
        }
        scannerService.updateRegionOfInterest(using: scanFrameView.focusRect)
    }

    var hasCameraPermission: Bool { isPermissionGranted }

    func checkCameraPermissionIfNeeded(completion: ((Bool) -> Void)? = nil) {
        scannerService.requestCameraPermission { [weak self] granted in
            guard let self else { return }
            self.isPermissionGranted = granted
            if granted {
                self.configureScannerIfNeeded()
                completion?(true)
            } else {
                self.accessDenied()
                completion?(false)
            }
        }
    }

    func startScanningIfNeeded() {
        guard isPermissionGranted else { return }
        scannerService.startRunning()
    }

    func stopScanning() {
        scannerService.stopRunning()
        if isTorchOn { setTorch(isOn: false) }
    }

    // MARK: - UI

    private func setupUI() {
        view.backgroundColor = .black

        scannerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scannerView)
        NSLayoutConstraint.activate([
            scannerView.topAnchor.constraint(equalTo: view.topAnchor),
            scannerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scannerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scannerView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])

        scanFrameView.translatesAutoresizingMaskIntoConstraints = false
        scannerView.addSubview(scanFrameView)
        NSLayoutConstraint.activate([
            scanFrameView.topAnchor.constraint(equalTo: scannerView.topAnchor),
            scanFrameView.leadingAnchor.constraint(equalTo: scannerView.leadingAnchor),
            scanFrameView.trailingAnchor.constraint(equalTo: scannerView.trailingAnchor),
            scanFrameView.bottomAnchor.constraint(equalTo: scannerView.bottomAnchor)
        ])

        infoView.backgroundColor = UIColor.black.withAlphaComponent(0.4)
        infoView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(infoView)
        NSLayoutConstraint.activate([
            infoView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            infoView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            infoView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            infoView.heightAnchor.constraint(equalToConstant: 120)
        ])

        controlsStackView.axis = .horizontal
        controlsStackView.alignment = .center
        controlsStackView.spacing = 16
        controlsStackView.translatesAutoresizingMaskIntoConstraints = false
        infoView.addSubview(controlsStackView)
        NSLayoutConstraint.activate([
            controlsStackView.centerXAnchor.constraint(equalTo: infoView.centerXAnchor),
            controlsStackView.centerYAnchor.constraint(equalTo: infoView.centerYAnchor)
        ])

        controlsStackView.addArrangedSubview(albumButton)
        controlsStackView.addArrangedSubview(generateButton)
        controlsStackView.addArrangedSubview(torchButton)
        controlsStackView.addArrangedSubview(debugStopButton)
        controlsStackView.addArrangedSubview(debugStartButton)
    }

    private func initialSetup() {
        navigationController?.navigationBar.barStyle = .black
        let cancelButton = UIBarButtonItem(title: "取消", style: .done, target: self, action: #selector(handleCancelAction))
        cancelButton.tintColor = .white
        navigationItem.rightBarButtonItem = cancelButton
    }

    private func configureScannerIfNeeded() {
        guard scannerService.previewLayer == nil else {
            scannerService.startRunning()
            return
        }
        do {
            try scannerService.configureSession()
            if let previewLayer = scannerService.previewLayer {
                scannerView.layer.insertSublayer(previewLayer, at: 0)
                previewLayer.frame = scannerView.bounds
            }
            scannerService.updateRegionOfInterest(using: scanFrameView.focusRect)
            scannerService.startRunning()
        } catch {
            Debug.log("[Scanner] configure failed: \(error)")
        }
    }

    // MARK: - Actions

    @objc private func handleCancelAction() {
        dismiss(animated: true)
    }

    @objc private func handleAlbumAction() {
        stopScanning()
        checkPhotoLibraryPermission()
    }

    @objc private func handleGenerateQRAction() {
        presentQRCodeInputAlert()
    }

    @objc private func handleTorchToggle() {
        setTorch(isOn: !isTorchOn)
    }

    @objc private func handleDebugStopAction() {
        stopScanning()
    }

    @objc private func handleDebugStartAction() {
        if hasCameraPermission {
            startScanningIfNeeded()
        } else {
            checkCameraPermissionIfNeeded { [weak self] granted in
                guard granted else { return }
                self?.startScanningIfNeeded()
            }
        }
    }

    private func presentQRCodeInputAlert() {
        let alert = UIAlertController(title: "輸入QRCode內容", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.placeholder = "請輸入要轉成QRCode的文字" }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "產生", style: .default, handler: { [weak self] _ in
            guard let self = self,
                  let text = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                  text.isEmpty == false,
                  let image = QRCodeImageProcessor.generateImage(from: text)
            else {
                self?.showAlert(message: "內容不可為空")
                return
            }
            let controller = QRCodeGeneratedViewController(text: text)
            controller.update(text: text, image: image)
            if let nav = self.navigationController {
                nav.pushViewController(controller, animated: true)
            } else {
                self.present(controller, animated: true)
            }
        }))
        present(alert, animated: true)
    }

    private func checkPhotoLibraryPermission() {
        let status: PHAuthorizationStatus
        if #available(iOS 14, *) {
            status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        } else {
            status = PHPhotoLibrary.authorizationStatus()
        }

        let isAuthorized: Bool
        if #available(iOS 14, *) {
            isAuthorized = status == .authorized || status == .limited
        } else {
            isAuthorized = status == .authorized
        }

        if isAuthorized {
            presentImagePicker()
            return
        }

        switch status {
        case .notDetermined:
            if #available(iOS 14, *) {
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized || newStatus == .limited {
                            self?.presentImagePicker()
                        } else {
                            self?.showAlert(message: "請至設定允許取用相簿")
                            self?.startScanningIfNeeded()
                        }
                    }
                }
            } else {
                PHPhotoLibrary.requestAuthorization { [weak self] newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized {
                            self?.presentImagePicker()
                        } else {
                            self?.showAlert(message: "請至設定允許取用相簿")
                            self?.startScanningIfNeeded()
                        }
                    }
                }
            }
        case .denied, .restricted:
            showAlert(message: "無法取用相簿，請至設定中開啟權限")
            startScanningIfNeeded()
        @unknown default:
            startScanningIfNeeded()
        }
    }

    private func presentImagePicker() {
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
            showAlert(message: "目前無法開啟相簿")
            startScanningIfNeeded()
            return
        }
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = .photoLibrary
        picker.modalPresentationStyle = .fullScreen
        present(picker, animated: true)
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
            updateTorchAppearance()
        } catch {
            Debug.log("Torch error: \(error.localizedDescription)")
        }
    }

    private func updateTorchAppearance() {
        if #available(iOS 13.0, *) {
            let imageName = isTorchOn ? "flashlight.on.fill" : "flashlight.off.fill"
            torchButton.setImage(UIImage(systemName: imageName), for: .normal)
        } else {
            torchButton.setTitle(isTorchOn ? "燈開" : "燈關", for: .normal)
        }
    }

    private func accessDenied() {
        showAlert(message: "無法取得相機權限，請至設定開啟相機")
    }

    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default))
        present(alert, animated: true)
    }

    private func makeTextButton(title: String, systemImage: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        button.layer.cornerRadius = 20
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
        if #available(iOS 13.0, *) {
            button.setImage(UIImage(systemName: systemImage), for: .normal)
            button.tintColor = .white
            button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -6, bottom: 0, right: 6)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    private func makeCircularButton(title: String, systemImage: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.tintColor = .white
        button.backgroundColor = UIColor.black.withAlphaComponent(0.6)
        button.layer.cornerRadius = 28
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 10, bottom: 10, right: 10)
        button.translatesAutoresizingMaskIntoConstraints = false
        if #available(iOS 13.0, *) {
            button.setImage(UIImage(systemName: systemImage), for: .normal)
        } else {
            button.setTitle(title, for: .normal)
            button.setTitleColor(.white, for: .normal)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 56),
            button.heightAnchor.constraint(equalToConstant: 56)
        ])
        return button
    }

    private func makeFilledButton(title: String, color: UIColor, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = color
        button.layer.cornerRadius = 20
        button.contentEdgeInsets = UIEdgeInsets(top: 10, left: 20, bottom: 10, right: 20)
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }
}

extension QRCodeScannerViewController: QRCodeScannerServiceDelegate {
    func scannerService(_ service: QRCodeScannerService, didDetect code: String, bounds: CGRect?) {
        AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))
        if let bounds, qrCodeFrameView.superview == nil {
            qrCodeFrameView.layer.borderColor = UIColor.purple.cgColor
            qrCodeFrameView.layer.borderWidth = 4
            qrCodeFrameView.layer.cornerRadius = 12
            scannerView.addSubview(qrCodeFrameView)
        }
        if let bounds {
            qrCodeFrameView.frame = bounds
        }
        scannerService.stopRunning()
        handleScanResult(code)
    }

    func scannerService(_ service: QRCodeScannerService, didFail error: QRCodeScannerService.Error) {
        showAlert(message: "掃描器初始化失敗：\(error)")
    }

    private func handleScanResult(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            showScanResultAlert(title: "掃描結果", message: "未偵測到有效內容")
            return
        }
        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            presentURLAlert(url: url)
        } else {
            showScanResultAlert(title: "掃描結果", message: "QRCode 結果為：\n\(trimmed)")
        }
    }

    private func showScanResultAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default) { [weak self] _ in
            self?.qrCodeFrameView.removeFromSuperview()
            self?.scannerService.startRunning()
        })
        present(alert, animated: true)
    }

    private func presentURLAlert(url: URL) {
        let alert = UIAlertController(title: "掃描到連結", message: url.absoluteString, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
            self?.qrCodeFrameView.removeFromSuperview()
            self?.scannerService.startRunning()
        })
        alert.addAction(UIAlertAction(title: "開啟", style: .default) { _ in
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
        })
        present(alert, animated: true)
    }
}

extension QRCodeScannerViewController {
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true) { [weak self] in
            self?.startScanningIfNeeded()
        }
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let image = (info[.editedImage] ?? info[.originalImage]) as? UIImage
        picker.dismiss(animated: true) { [weak self] in
            guard let self else { return }
            guard let image, let value = QRCodeImageProcessor.decode(from: image) else {
                self.showAlert(message: "未偵測到QRCode，請重新選擇")
                self.startScanningIfNeeded()
                return
            }
            self.handleScanResult(value)
        }
    }
}
