//
//  QRContainerViewController.swift
//  NotificationTest
//
//  Created by Codex on 2025/03/17.
//

import UIKit
import SnapKit

final class QRContainerViewController: UIViewController {
    private enum Mode: Int {
        case scanner = 0
        case myQR = 1
    }

    private let contentContainerView = UIView()
    private lazy var segmentedControl: UISegmentedControl = {
        let control = UISegmentedControl(items: ["掃描", "我的QRCode"])
        control.selectedSegmentIndex = Mode.scanner.rawValue
        control.addTarget(self, action: #selector(handleSegmentChange(_:)), for: .valueChanged)
        return control
    }()

    private lazy var scannerViewController = QRCodeScannerViewController()
    private lazy var generatedViewController = QRCodeGeneratedViewController(text: defaultQRText)

    private let defaultQRText = "您好，以下提供我的收款帳號\n香港3345678"
    private var currentMode: Mode = .scanner
    private var lifecycleObservers: [NSObjectProtocol] = []
    private var isContainerVisible = false

    deinit {
        lifecycleObservers.forEach { NotificationCenter.default.removeObserver($0) }
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        setupNavigationBar()
        setupLayout()
        embedChildControllers()
        observeAppLifecycle()
        updateVisibleController(for: currentMode)
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        isContainerVisible = true
        Debug.log("[QRContainer] viewDidAppear, mode=\(currentMode)")
        if currentMode == .scanner {
            ensureScannerActive()
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        isContainerVisible = false
        Debug.log("[QRContainer] viewWillDisappear, stop scanning")
        scannerViewController.stopScanning()
    }

    private func setupNavigationBar() {
        navigationItem.titleView = segmentedControl
        let closeButton = UIBarButtonItem(title: "取消", style: .done, target: self, action: #selector(handleCloseTapped))
        closeButton.tintColor = .white
        navigationItem.rightBarButtonItem = closeButton
        navigationController?.navigationBar.barStyle = .black
        navigationController?.navigationBar.tintColor = .white
    }

    private func setupLayout() {
        view.addSubview(contentContainerView)
        contentContainerView.snp.makeConstraints { make in
            make.edges.equalTo(view.safeAreaLayoutGuide)
        }
    }

    private func embedChildControllers() {
        addChild(scannerViewController)
        contentContainerView.addSubview(scannerViewController.view)
        scannerViewController.view.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        scannerViewController.didMove(toParent: self)

        addChild(generatedViewController)
        contentContainerView.addSubview(generatedViewController.view)
        generatedViewController.view.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        generatedViewController.didMove(toParent: self)

        generatedViewController.view.isHidden = false
        generatedViewController.view.alpha = 0
    }

    private func observeAppLifecycle() {
        let center = NotificationCenter.default
        let willResign = center.addObserver(forName: UIApplication.willResignActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            if self.currentMode == .scanner {
                Debug.log("[QRContainer] willResignActive -> stop scanning")
                self.scannerViewController.stopScanning()
            }
        }

        let didBecomeActive = center.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            if self.currentMode == .scanner {
                Debug.log("[QRContainer] didBecomeActive, visible=\(self.isContainerVisible)")
                if self.isContainerVisible {
                    self.scannerViewController.startScanningIfNeeded()
                }
            }
        }

        lifecycleObservers = [willResign, didBecomeActive]
    }

    private func updateVisibleController(for mode: Mode) {
        currentMode = mode
        let showScanner = mode == .scanner
        generatedViewController.view.alpha = showScanner ? 0 : 1
    }

    private func activateMode(_ mode: Mode) {
        updateVisibleController(for: mode)
        if mode == .scanner {
            Debug.log("[QRContainer] activate scanner mode, visible=\(isContainerVisible)")
            if isContainerVisible {
                ensureScannerActive()
            }
        } else {
            Debug.log("[QRContainer] switch to image mode, stop scanning")
            scannerViewController.stopScanning()
        }
    }

    private func ensureScannerActive() {
        if scannerViewController.hasCameraPermission {
            Debug.log("[QRContainer] permission already granted -> start scanning")
            scannerViewController.startScanningIfNeeded()
        } else {
            requestScannerAccess()
        }
    }

    private func requestScannerAccess() {
        scannerViewController.checkCameraPermissionIfNeeded { [weak self] granted in
            guard let self else { return }
            Debug.log("[QRContainer] permission result: \(granted)")
            if granted {
                self.scannerViewController.startScanningIfNeeded()
            } else {
                self.fallbackToImageModeWithAlert()
            }
        }
    }

    private func fallbackToImageModeWithAlert() {
        Debug.log("[QRContainer] fallback to image mode due to permission")
        segmentedControl.selectedSegmentIndex = Mode.myQR.rawValue
        activateMode(.myQR)

        let alert = UIAlertController(
            title: "無法使用相機",
            message: "請開啟相機權限以使用掃描功能",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "前往設定", style: .default, handler: { _ in
            guard let settingsURL = URL(string: UIApplication.openSettingsURLString) else { return }
            if UIApplication.shared.canOpenURL(settingsURL) {
                UIApplication.shared.open(settingsURL, options: [:], completionHandler: nil)
            }
        }))
        present(alert, animated: true)
    }

    private func presentManualQRCodeInput() {
        let alert = UIAlertController(title: "輸入QRCode內容", message: nil, preferredStyle: .alert)
        alert.addTextField { textField in
            textField.placeholder = "請輸入要轉成QRCode的文字"
        }
        alert.addAction(UIAlertAction(title: "取消", style: .cancel))
        alert.addAction(UIAlertAction(title: "產生", style: .default, handler: { [weak self] _ in
            guard
                let self,
                let text = alert.textFields?.first?.text?.trimmingCharacters(in: .whitespacesAndNewlines),
                text.isEmpty == false,
                let image = QRCodeGeneratedViewController.generateQRCodeImage(from: text)
            else {
                self?.showToast(message: "內容不可為空")
                return
            }
            self.generatedViewController.update(text: text, image: image)
            self.segmentedControl.selectedSegmentIndex = Mode.myQR.rawValue
            self.activateMode(.myQR)
        }))

        present(alert, animated: true)
    }

    private func handleScannerDetection(value: String) {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.isEmpty == false else {
            showScanAlert(title: "掃描結果", message: "未偵測到有效內容")
            return
        }

        if let url = URL(string: trimmed), let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme) {
            presentURLAlert(url: url)
        } else {
            showScanAlert(title: "掃描結果", message: "QRCode 結果為：\n\(trimmed)")
        }
    }

    private func showScanAlert(title: String, message: String) {
        let alert = UIAlertController(title: title, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default) { [weak self] _ in
            self?.scannerViewController.startScanningIfNeeded()
        })
        present(alert, animated: true)
    }

    private func presentURLAlert(url: URL) {
        let alert = UIAlertController(title: "掃描到連結", message: url.absoluteString, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "取消", style: .cancel) { [weak self] _ in
            self?.scannerViewController.startScanningIfNeeded()
        })
        alert.addAction(UIAlertAction(title: "開啟", style: .default) { [weak self] _ in
            UIApplication.shared.open(url, options: [:], completionHandler: nil)
            self?.scannerViewController.startScanningIfNeeded()
        })
        present(alert, animated: true)
    }

    private func showToast(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default))
        present(alert, animated: true)
    }

    @objc private func handleSegmentChange(_ sender: UISegmentedControl) {
        let selectedMode = Mode(rawValue: sender.selectedSegmentIndex) ?? .scanner
        Debug.log("[QRContainer] segment changed -> \(selectedMode)")
        activateMode(selectedMode)
    }

    @objc private func handleCloseTapped() {
        Debug.log("[QRContainer] close tapped")
        dismiss(animated: false)
    }
}
