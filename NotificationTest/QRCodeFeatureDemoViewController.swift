import AVFoundation
import AudioToolbox
import Photos
import QRCodeFeature
import UIKit

final class QRCodeFeatureDemoViewController: UIViewController {
    private enum Mode {
        case scanner
        case myAccount
    }

    private let myAccountPayload: String
    private let scannerService = QRCodeScannerService()
    private let scanFrameHorizontalInset: CGFloat = 20
    private let scanFrameFixedHeight: CGFloat = 280
    private let roiPadding: CGFloat = 16

    private let previewContainerView = UIView()
    private let scanAreaContainerView = UIView()
    private let scanFrameView = QRCodeScanFrameView(
        style: QRCodeScanFrameStyle(
            overlayColor: .clear,
            overlayAlpha: 0,
            cornerColor: UIColor.qrAccent,
            cornerLength: 40,
            cornerWidth: 8,
            cornerRadius: 8,
            focusSideLengthRatio: 0.86
        )
    )

    private let modeContainerView = UIView()
    private let scannerTabButton = UIButton(type: .system)
    private let myAccountTabButton = UIButton(type: .system)
    private let closeButton = UIButton(type: .system)

    private let myAccountContainerView = UIView()
    private let myAccountImageView = UIImageView()
    private let myAccountTextLabel = UILabel()

    private let actionButtonsStackView = UIStackView()
    private lazy var albumButton = makeCircleButton(
        systemImage: "photo.on.rectangle",
        fallbackTitle: "相簿",
        action: #selector(handleAlbumTapped)
    )
    private lazy var torchButton = makeCircleButton(
        systemImage: "bolt.slash",
        fallbackTitle: "燈",
        action: #selector(handleTorchTapped)
    )

    private var mode: Mode = .scanner
    private var hasCameraPermission = false
    private var isTorchOn = false
    private var qrCodeBoundsView = UIView()

    init(myAccountPayload: String = "my-account-id-001") {
        self.myAccountPayload = myAccountPayload
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        if isTorchOn {
            setTorch(isOn: false)
        }
        scannerService.stopRunning()
        Debug.log("[QRDemo] deinit")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Debug.log("[QRDemo] viewDidLoad")
        scannerService.delegate = self
        setupUI()
        updateTabAppearance(animated: false)
        updateMyAccountView()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        if mode == .scanner {
            requestCameraPermissionAndStartIfNeeded()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopScanning()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        if let previewLayer = scannerService.previewLayer {
            previewLayer.frame = previewContainerView.bounds
        }
        let frameWidth = scanAreaContainerView.bounds.width - (scanFrameHorizontalInset * 2)
        guard frameWidth > 0 else { return }
        let frameHeight = min(scanFrameFixedHeight, scanAreaContainerView.bounds.height)
        let frameY = (scanAreaContainerView.bounds.height - frameHeight) / 2
        let scanRect = CGRect(x: scanFrameHorizontalInset, y: frameY, width: frameWidth, height: frameHeight)
        let expandedRect = scanRect.insetBy(dx: -roiPadding, dy: -roiPadding).intersection(scanAreaContainerView.bounds)

        // 視覺掃描框固定為 scanRect，ROI 外擴一點以保留 QRCode 安全邊界。
        scanFrameView.setFocusRect(scanRect)
        let roiRect = scanFrameView.convert(expandedRect, to: previewContainerView)
        scannerService.updateRegionOfInterest(using: roiRect)
    }

    private func setupUI() {
        view.backgroundColor = .qrBackground

        previewContainerView.backgroundColor = .qrBackground
        previewContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(previewContainerView)

        closeButton.translatesAutoresizingMaskIntoConstraints = false
        closeButton.tintColor = .qrAccent
        if #available(iOS 13.0, *) {
            closeButton.setImage(UIImage(systemName: "xmark"), for: .normal)
        } else {
            closeButton.setTitle("X", for: .normal)
            closeButton.setTitleColor(.qrAccent, for: .normal)
        }
        closeButton.addTarget(self, action: #selector(handleCloseTapped), for: .touchUpInside)
        view.addSubview(closeButton)

        modeContainerView.translatesAutoresizingMaskIntoConstraints = false
        modeContainerView.backgroundColor = UIColor.white.withAlphaComponent(0.6)
        modeContainerView.layer.cornerRadius = 18
        view.addSubview(modeContainerView)

        configureTabButton(scannerTabButton, title: "掃描QRCode", action: #selector(handleScannerTabTapped))
        configureTabButton(myAccountTabButton, title: "我的帳號", action: #selector(handleMyAccountTabTapped))

        let tabStackView = UIStackView(arrangedSubviews: [scannerTabButton, myAccountTabButton])
        tabStackView.axis = .horizontal
        tabStackView.distribution = .fillEqually
        tabStackView.spacing = 8
        tabStackView.translatesAutoresizingMaskIntoConstraints = false
        modeContainerView.addSubview(tabStackView)

        scanAreaContainerView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scanAreaContainerView)

        scanFrameView.translatesAutoresizingMaskIntoConstraints = false
        scanAreaContainerView.addSubview(scanFrameView)

        myAccountContainerView.translatesAutoresizingMaskIntoConstraints = false
        myAccountContainerView.isHidden = true
        scanAreaContainerView.addSubview(myAccountContainerView)

        myAccountImageView.translatesAutoresizingMaskIntoConstraints = false
        myAccountImageView.backgroundColor = .white
        myAccountImageView.layer.cornerRadius = 16
        myAccountImageView.layer.masksToBounds = true
        myAccountImageView.contentMode = .scaleAspectFit
        myAccountContainerView.addSubview(myAccountImageView)

        myAccountTextLabel.translatesAutoresizingMaskIntoConstraints = false
        myAccountTextLabel.textColor = .white
        myAccountTextLabel.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        myAccountTextLabel.textAlignment = .center
        myAccountContainerView.addSubview(myAccountTextLabel)

        actionButtonsStackView.axis = .horizontal
        actionButtonsStackView.spacing = 28
        actionButtonsStackView.alignment = .center
        actionButtonsStackView.distribution = .fillEqually
        actionButtonsStackView.translatesAutoresizingMaskIntoConstraints = false
        actionButtonsStackView.addArrangedSubview(albumButton)
        actionButtonsStackView.addArrangedSubview(torchButton)
        view.addSubview(actionButtonsStackView)

        NSLayoutConstraint.activate([
            previewContainerView.topAnchor.constraint(equalTo: view.topAnchor),
            previewContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            previewContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            previewContainerView.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            closeButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            closeButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            closeButton.widthAnchor.constraint(equalToConstant: 36),
            closeButton.heightAnchor.constraint(equalToConstant: 36),

            modeContainerView.topAnchor.constraint(equalTo: closeButton.bottomAnchor, constant: 24),
            modeContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 28),
            modeContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -28),
            modeContainerView.heightAnchor.constraint(equalToConstant: 66),

            tabStackView.topAnchor.constraint(equalTo: modeContainerView.topAnchor, constant: 8),
            tabStackView.leadingAnchor.constraint(equalTo: modeContainerView.leadingAnchor, constant: 8),
            tabStackView.trailingAnchor.constraint(equalTo: modeContainerView.trailingAnchor, constant: -8),
            tabStackView.bottomAnchor.constraint(equalTo: modeContainerView.bottomAnchor, constant: -8),

            actionButtonsStackView.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            actionButtonsStackView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -52),
            actionButtonsStackView.heightAnchor.constraint(equalToConstant: 72),

            scanAreaContainerView.topAnchor.constraint(equalTo: modeContainerView.bottomAnchor, constant: 36),
            scanAreaContainerView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scanAreaContainerView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scanAreaContainerView.bottomAnchor.constraint(equalTo: actionButtonsStackView.topAnchor, constant: -30),

            scanFrameView.topAnchor.constraint(equalTo: scanAreaContainerView.topAnchor),
            scanFrameView.leadingAnchor.constraint(equalTo: scanAreaContainerView.leadingAnchor),
            scanFrameView.trailingAnchor.constraint(equalTo: scanAreaContainerView.trailingAnchor),
            scanFrameView.bottomAnchor.constraint(equalTo: scanAreaContainerView.bottomAnchor),

            myAccountContainerView.topAnchor.constraint(equalTo: scanAreaContainerView.topAnchor),
            myAccountContainerView.leadingAnchor.constraint(equalTo: scanAreaContainerView.leadingAnchor),
            myAccountContainerView.trailingAnchor.constraint(equalTo: scanAreaContainerView.trailingAnchor),
            myAccountContainerView.bottomAnchor.constraint(equalTo: scanAreaContainerView.bottomAnchor),

            myAccountImageView.centerXAnchor.constraint(equalTo: myAccountContainerView.centerXAnchor),
            myAccountImageView.centerYAnchor.constraint(equalTo: myAccountContainerView.centerYAnchor, constant: -22),
            myAccountImageView.widthAnchor.constraint(equalTo: myAccountContainerView.widthAnchor, multiplier: 0.58),
            myAccountImageView.heightAnchor.constraint(equalTo: myAccountImageView.widthAnchor),

            myAccountTextLabel.topAnchor.constraint(equalTo: myAccountImageView.bottomAnchor, constant: 18),
            myAccountTextLabel.leadingAnchor.constraint(equalTo: myAccountContainerView.leadingAnchor, constant: 20),
            myAccountTextLabel.trailingAnchor.constraint(equalTo: myAccountContainerView.trailingAnchor, constant: -20)
        ])
    }

    private func configureTabButton(_ button: UIButton, title: String, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.setTitleColor(.qrInactiveText, for: .normal)
        button.setTitleColor(.qrActiveText, for: .selected)
        button.backgroundColor = .clear
        button.layer.cornerRadius = 14
        button.titleLabel?.font = UIFont.systemFont(ofSize: 22, weight: .semibold)
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func makeCircleButton(systemImage: String, fallbackTitle: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.translatesAutoresizingMaskIntoConstraints = false
        button.backgroundColor = UIColor.qrActionBackground
        button.tintColor = .qrAccent
        button.layer.cornerRadius = 36
        if #available(iOS 13.0, *) {
            button.setImage(UIImage(systemName: systemImage), for: .normal)
        } else {
            button.setTitle(fallbackTitle, for: .normal)
            button.setTitleColor(.qrAccent, for: .normal)
            button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .medium)
        }
        button.addTarget(self, action: action, for: .touchUpInside)
        NSLayoutConstraint.activate([
            button.widthAnchor.constraint(equalToConstant: 72),
            button.heightAnchor.constraint(equalToConstant: 72)
        ])
        return button
    }

    private func updateTabAppearance(animated: Bool) {
        scannerTabButton.isSelected = mode == .scanner
        myAccountTabButton.isSelected = mode == .myAccount
        scannerTabButton.backgroundColor = mode == .scanner ? .white : .clear
        myAccountTabButton.backgroundColor = mode == .myAccount ? .white : .clear
        scannerTabButton.layer.shadowOpacity = mode == .scanner ? 0.18 : 0
        scannerTabButton.layer.shadowRadius = 4
        scannerTabButton.layer.shadowOffset = CGSize(width: 0, height: 1)
        myAccountTabButton.layer.shadowOpacity = mode == .myAccount ? 0.18 : 0
        myAccountTabButton.layer.shadowRadius = 4
        myAccountTabButton.layer.shadowOffset = CGSize(width: 0, height: 1)

        let applyVisibility = {
            let scannerVisible = self.mode == .scanner
            self.scanFrameView.alpha = scannerVisible ? 1 : 0
            self.myAccountContainerView.isHidden = scannerVisible
            self.actionButtonsStackView.alpha = scannerVisible ? 1 : 0
        }

        if animated {
            UIView.animate(withDuration: 0.2, animations: applyVisibility)
        } else {
            applyVisibility()
        }
    }

    private func updateMyAccountView() {
        myAccountTextLabel.text = myAccountPayload
        myAccountImageView.image = QRCodeImageProcessor.generateImage(from: myAccountPayload)
    }

    private func requestCameraPermissionAndStartIfNeeded() {
        scannerService.requestCameraPermission { [weak self] granted in
            guard let self else { return }
            self.hasCameraPermission = granted
            Debug.log("[QRDemo] camera permission granted: \(granted)")
            if granted {
                self.configureScannerIfNeededAndStart()
            } else {
                self.showAlert(message: "無法取得相機權限，請到設定開啟相機")
            }
        }
    }

    private func configureScannerIfNeededAndStart() {
        if scannerService.previewLayer == nil {
            do {
                try scannerService.configureSession()
                if let previewLayer = scannerService.previewLayer {
                    previewContainerView.layer.insertSublayer(previewLayer, at: 0)
                    previewLayer.frame = previewContainerView.bounds
                }
            } catch {
                Debug.log("[QRDemo] scanner configure failed: \(error)")
                showAlert(message: "掃描器初始化失敗")
                return
            }
        }
        guard mode == .scanner else { return }
        scannerService.startRunning()
    }

    private func stopScanning() {
        scannerService.stopRunning()
        if isTorchOn {
            setTorch(isOn: false)
        }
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
            updateTorchButtonAppearance()
            Debug.log("[QRDemo] torch state: \(isOn)")
        } catch {
            Debug.log("[QRDemo] torch error: \(error.localizedDescription)")
        }
    }

    private func updateTorchButtonAppearance() {
        guard #available(iOS 13.0, *) else {
            torchButton.setTitle(isTorchOn ? "燈開" : "燈", for: .normal)
            return
        }
        let imageName = isTorchOn ? "bolt.fill" : "bolt.slash"
        torchButton.setImage(UIImage(systemName: imageName), for: .normal)
    }

    private func openImagePicker() {
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
            showAlert(message: "目前無法開啟相簿")
            return
        }
        let picker = UIImagePickerController()
        picker.delegate = self
        picker.sourceType = .photoLibrary
        picker.modalPresentationStyle = .fullScreen
        present(picker, animated: true)
    }

    private func requestPhotoPermissionAndOpenPicker() {
        let status: PHAuthorizationStatus
        if #available(iOS 14.0, *) {
            status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        } else {
            status = PHPhotoLibrary.authorizationStatus()
        }

        let alreadyAllowed: Bool
        if #available(iOS 14.0, *) {
            alreadyAllowed = status == .authorized || status == .limited
        } else {
            alreadyAllowed = status == .authorized
        }

        if alreadyAllowed {
            openImagePicker()
            return
        }

        switch status {
        case .authorized:
            openImagePicker()
        case .limited:
            if #available(iOS 14.0, *) {
                openImagePicker()
            } else {
                openImagePicker()
            }
        case .notDetermined:
            if #available(iOS 14.0, *) {
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized || newStatus == .limited {
                            self?.openImagePicker()
                        } else {
                            self?.showAlert(message: "請到設定開啟相簿權限")
                            self?.configureScannerIfNeededAndStart()
                        }
                    }
                }
            } else {
                PHPhotoLibrary.requestAuthorization { [weak self] newStatus in
                    DispatchQueue.main.async {
                        if newStatus == .authorized {
                            self?.openImagePicker()
                        } else {
                            self?.showAlert(message: "請到設定開啟相簿權限")
                            self?.configureScannerIfNeededAndStart()
                        }
                    }
                }
            }
        case .denied, .restricted:
            showAlert(message: "請到設定開啟相簿權限")
            configureScannerIfNeededAndStart()
        @unknown default:
            configureScannerIfNeededAndStart()
        }
    }

    private func showScanResult(_ value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            showResultAlert(title: "掃描結果", message: "未偵測到有效內容")
            return
        }

        if let url = URL(string: trimmed),
           let scheme = url.scheme?.lowercased(),
           scheme == "http" || scheme == "https" {
            let alert = UIAlertController(title: "掃描到連結", message: url.absoluteString, preferredStyle: .alert)
            alert.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
                self?.qrCodeBoundsView.removeFromSuperview()
                self?.configureScannerIfNeededAndStart()
            })
            alert.addAction(UIAlertAction(title: "開啟", style: .default) { _ in
                UIApplication.shared.open(url, options: [:], completionHandler: nil)
            })
            present(alert, animated: true)
        } else {
            showResultAlert(title: "掃描結果", message: trimmed)
        }
    }

    private func showResultAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default) { [weak self] _ in
            self?.qrCodeBoundsView.removeFromSuperview()
            self?.configureScannerIfNeededAndStart()
        })
        present(alert, animated: true)
    }

    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default))
        present(alert, animated: true)
    }

    @objc private func handleCloseTapped() {
        Debug.log("[QRDemo] close tapped")
        dismiss(animated: true)
    }

    @objc private func handleScannerTabTapped() {
        guard mode != .scanner else { return }
        mode = .scanner
        updateTabAppearance(animated: true)
        if hasCameraPermission {
            configureScannerIfNeededAndStart()
        } else {
            requestCameraPermissionAndStartIfNeeded()
        }
    }

    @objc private func handleMyAccountTabTapped() {
        guard mode != .myAccount else { return }
        mode = .myAccount
        updateTabAppearance(animated: true)
        stopScanning()
    }

    @objc private func handleAlbumTapped() {
        stopScanning()
        requestPhotoPermissionAndOpenPicker()
    }

    @objc private func handleTorchTapped() {
        setTorch(isOn: !isTorchOn)
    }
}

extension QRCodeFeatureDemoViewController: QRCodeScannerServiceDelegate {
    func scannerService(_ service: QRCodeScannerService, didDetect code: String, bounds: CGRect?) {
        AudioServicesPlaySystemSound(SystemSoundID(kSystemSoundID_Vibrate))
        service.stopRunning()
        if let bounds {
            if qrCodeBoundsView.superview == nil {
                qrCodeBoundsView.layer.borderColor = UIColor.qrAccent.cgColor
                qrCodeBoundsView.layer.borderWidth = 3
                qrCodeBoundsView.layer.cornerRadius = 10
                previewContainerView.addSubview(qrCodeBoundsView)
            }
            qrCodeBoundsView.frame = bounds
        }
        Debug.log("[QRDemo] code detected")
        showScanResult(code)
    }

    func scannerService(_ service: QRCodeScannerService, didFail error: QRCodeScannerService.Error) {
        Debug.log("[QRDemo] scanner service error: \(error)")
        showAlert(message: "掃描失敗：\(error)")
    }
}

extension QRCodeFeatureDemoViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {
    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        picker.dismiss(animated: true) { [weak self] in
            self?.configureScannerIfNeededAndStart()
        }
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let pickedImage = (info[.editedImage] ?? info[.originalImage]) as? UIImage
        picker.dismiss(animated: true) { [weak self] in
            guard let self else { return }
            guard let pickedImage, let result = QRCodeImageProcessor.decode(from: pickedImage) else {
                self.showAlert(message: "未偵測到QRCode，請重新選擇")
                self.configureScannerIfNeededAndStart()
                return
            }
            self.showScanResult(result)
        }
    }
}

private extension UIColor {
    static let qrBackground = UIColor(red: 0 / 255, green: 53 / 255, blue: 79 / 255, alpha: 1)
    static let qrAccent = UIColor(red: 68 / 255, green: 205 / 255, blue: 242 / 255, alpha: 1)
    static let qrActionBackground = UIColor(red: 0 / 255, green: 98 / 255, blue: 129 / 255, alpha: 0.55)
    static let qrActiveText = UIColor(red: 0 / 255, green: 53 / 255, blue: 79 / 255, alpha: 1)
    static let qrInactiveText = UIColor(red: 0 / 255, green: 53 / 255, blue: 79 / 255, alpha: 0.85)
}
