//
//  QRCodeGeneratedViewController.swift
//  NotificationTest
//
//  Created by Codex on 2025/03/17.
//

import CoreImage
import Photos
import SnapKit
import UIKit

final class QRCodeGeneratedViewController: UIViewController {
    private let qrText: String
    private let qrImage: UIImage
    private let expiryDate: Date
    private static let qrContext = CIContext()

    private let contentStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .fill
        stack.spacing = 20
        return stack
    }()

    private let shareContainerView: UIView = {
        let view = UIView()
        view.backgroundColor = UIColor.secondarySystemBackground
        view.layer.cornerRadius = 16
        view.clipsToBounds = true
        return view
    }()

    private let shareContentStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.layoutMargins = UIEdgeInsets(top: 20, left: 20, bottom: 20, right: 20)
        stack.isLayoutMarginsRelativeArrangement = true
        return stack
    }()

    private let qrImageView: UIImageView = {
        let imageView = UIImageView()
        imageView.contentMode = .scaleAspectFit
        imageView.layer.borderColor = UIColor.lightGray.cgColor
        imageView.layer.borderWidth = 1
        imageView.layer.cornerRadius = 12
        imageView.clipsToBounds = true
        return imageView
    }()

    private let expiryLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        label.textColor = .secondaryLabel
        label.numberOfLines = 1
        return label
    }()

    private let textLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.numberOfLines = 0
        label.font = UIFont.systemFont(ofSize: 16)
        return label
    }()

    private lazy var actionsStackView: UIStackView = {
        let stack = UIStackView()
        stack.axis = .horizontal
        stack.spacing = 16
        stack.distribution = .fillEqually
        return stack
    }()

    private lazy var shareButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.title = "分享"
        configuration.image = UIImage(systemName: "square.and.arrow.up")
        configuration.imagePadding = 6
        configuration.baseBackgroundColor = UIColor.systemBlue
        configuration.baseForegroundColor = .white

        let button = UIButton(type: .system)
        button.configuration = configuration
        button.addTarget(self, action: #selector(handleShareAction), for: .touchUpInside)
        return button
    }()

    private lazy var saveButton: UIButton = {
        var configuration = UIButton.Configuration.filled()
        configuration.title = "下載"
        configuration.image = UIImage(systemName: "square.and.arrow.down")
        configuration.imagePadding = 6
        configuration.baseBackgroundColor = UIColor.systemTeal
        configuration.baseForegroundColor = .white

        let button = UIButton(type: .system)
        button.configuration = configuration
        button.addTarget(self, action: #selector(handleSaveAction), for: .touchUpInside)
        return button
    }()

    init(qrText: String, qrImage: UIImage) {
        self.qrText = qrText
        self.qrImage = qrImage
        self.expiryDate = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date()
        super.init(nibName: nil, bundle: nil)
    }

    convenience init(defaultText: String) {
        let image = QRCodeGeneratedViewController.generateQRCodeImage(from: defaultText) ?? UIImage()
        self.init(qrText: defaultText, qrImage: image)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    static func generateQRCodeImage(from text: String) -> UIImage? {
        guard let data = text.data(using: .utf8),
              let filter = CIFilter(name: "CIQRCodeGenerator")
        else { return nil }
        filter.setValue(data, forKey: "inputMessage")
        filter.setValue("Q", forKey: "inputCorrectionLevel")

        guard let outputImage = filter.outputImage else { return nil }
        let scaleTransform = CGAffineTransform(scaleX: 10, y: 10)
        let scaledImage = outputImage.transformed(by: scaleTransform)
        if let cgImage = qrContext.createCGImage(scaledImage, from: scaledImage.extent) {
            return UIImage(cgImage: cgImage)
        }
        return nil
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "QRCode"
        navigationItem.largeTitleDisplayMode = .never

        setupLayout()
        configureContent()
    }

    private func setupLayout() {
        view.addSubview(contentStackView)
        contentStackView.snp.makeConstraints { make in
            make.top.equalTo(view.safeAreaLayoutGuide).offset(40)
            make.left.equalToSuperview().offset(24)
            make.right.equalToSuperview().offset(-24)
        }

        qrImageView.snp.makeConstraints { make in
            make.width.height.equalTo(220)
        }

        actionsStackView.addArrangedSubview(shareButton)
        actionsStackView.addArrangedSubview(saveButton)

        shareContainerView.addSubview(shareContentStackView)
        shareContentStackView.snp.makeConstraints { make in
            make.edges.equalToSuperview()
        }
        shareContentStackView.addArrangedSubview(qrImageView)
        shareContentStackView.addArrangedSubview(expiryLabel)
        shareContentStackView.addArrangedSubview(textLabel)

        contentStackView.addArrangedSubview(shareContainerView)
        shareContainerView.snp.makeConstraints { make in
            make.width.equalTo(contentStackView)
        }
        contentStackView.addArrangedSubview(actionsStackView)

        actionsStackView.snp.makeConstraints { make in
            make.width.equalTo(contentStackView)
        }
    }

    private func configureContent() {
        qrImageView.image = qrImage
        textLabel.text = qrText
        expiryLabel.text = "有效時間：" + formattedExpiryDate()
    }

    private func formattedExpiryDate() -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "yyyyMMdd HH:mm"
        return formatter.string(from: expiryDate)
    }

    @objc private func handleShareAction() {
        guard let image = renderShareImage() else { return }
        
        let text = "您好，以下提供我的收款帳號 \n 香港3345678"
        
        let activity = UIActivityViewController(activityItems: [text, image], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = view
        present(activity, animated: true)
    }

    @objc private func handleSaveAction() {
        let status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        switch status {
        case .authorized, .limited:
            saveImageToLibrary()
        case .notDetermined:
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { [weak self] newStatus in
                DispatchQueue.main.async {
                    if newStatus == .authorized || newStatus == .limited {
                        self?.saveImageToLibrary()
                    } else {
                        self?.showAlert(message: "無法存取相簿，請至設定中開啟權限")
                    }
                }
            }
        case .denied, .restricted:
            showAlert(message: "無法存取相簿，請至設定中開啟權限")
        @unknown default:
            break
        }
    }

    private func saveImageToLibrary() {
        guard let image = renderShareImage() else { return }
        UIImageWriteToSavedPhotosAlbum(image, self, #selector(image(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func image(
        _ image: UIImage,
        didFinishSavingWithError error: Error?,
        contextInfo: UnsafeRawPointer?
    ) {
        let message = (error == nil) ? "已儲存至相簿" : "儲存失敗：\(error?.localizedDescription ?? "未知錯誤")"
        showAlert(message: message)
    }

    private func showAlert(message: String) {
        let alert = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "確定", style: .default))
        present(alert, animated: true)
    }

    private func renderShareImage() -> UIImage? {
        view.layoutIfNeeded()
        let renderer = UIGraphicsImageRenderer(bounds: shareContainerView.bounds)
        return renderer.image { _ in
            shareContainerView.drawHierarchy(in: shareContainerView.bounds, afterScreenUpdates: true)
        }
    }
}
