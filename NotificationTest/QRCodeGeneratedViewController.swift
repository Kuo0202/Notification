import Photos
import UIKit
import QRCodeFeature

final class QRCodeGeneratedViewController: UIViewController {
    private var qrText: String
    private var qrImage: UIImage
    private var expiryDate: Date

    private let contentStackView = UIStackView()
    private let cardView = UIView()
    private let cardStackView = UIStackView()
    private let qrImageView = UIImageView()
    private let expiryLabel = UILabel()
    private let textLabel = UILabel()
    private let actionsStackView = UIStackView()

    private lazy var shareButton: UIButton = makeActionButton(title: "分享", systemImage: "square.and.arrow.up", backgroundColor: UIColor.qrfPrimaryTint, selector: #selector(handleShare))
    private lazy var saveButton: UIButton = makeActionButton(title: "下載", systemImage: "square.and.arrow.down", backgroundColor: UIColor.qrfSecondaryTint, selector: #selector(handleSave))

    init(text: String) {
        self.qrText = text
        self.qrImage = QRCodeImageProcessor.generateImage(from: text) ?? UIImage()
        self.expiryDate = Date().addingTimeInterval(60 * 60 * 24)
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(text: String, image: UIImage? = nil) {
        qrText = text
        qrImage = image ?? QRCodeImageProcessor.generateImage(from: text) ?? UIImage()
        expiryDate = Date().addingTimeInterval(60 * 60 * 24)
        configureContent()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .qrfSystemBackground
        setupLayout()
        configureContent()
    }

    private func setupLayout() {
        contentStackView.axis = .vertical
        contentStackView.spacing = 24
        contentStackView.alignment = .fill
        contentStackView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(contentStackView)
        NSLayoutConstraint.activate([
            contentStackView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 32),
            contentStackView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            contentStackView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24),
            contentStackView.bottomAnchor.constraint(lessThanOrEqualTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -24)
        ])

        cardView.backgroundColor = .qrfSecondaryBackground
        cardView.layer.cornerRadius = 16
        cardView.layer.borderColor = UIColor.qrfSeparator.cgColor
        cardView.layer.borderWidth = 1
        cardView.translatesAutoresizingMaskIntoConstraints = false
        contentStackView.addArrangedSubview(cardView)

        cardStackView.axis = .vertical
        cardStackView.alignment = .center
        cardStackView.spacing = 12
        cardStackView.layoutMargins = UIEdgeInsets(top: 24, left: 24, bottom: 24, right: 24)
        cardStackView.isLayoutMarginsRelativeArrangement = true
        cardStackView.translatesAutoresizingMaskIntoConstraints = false
        cardView.addSubview(cardStackView)
        NSLayoutConstraint.activate([
            cardStackView.topAnchor.constraint(equalTo: cardView.topAnchor),
            cardStackView.leadingAnchor.constraint(equalTo: cardView.leadingAnchor),
            cardStackView.trailingAnchor.constraint(equalTo: cardView.trailingAnchor),
            cardStackView.bottomAnchor.constraint(equalTo: cardView.bottomAnchor)
        ])

        qrImageView.contentMode = .scaleAspectFit
        qrImageView.layer.cornerRadius = 12
        qrImageView.clipsToBounds = true
        qrImageView.layer.borderColor = UIColor.lightGray.cgColor
        qrImageView.layer.borderWidth = 1
        qrImageView.translatesAutoresizingMaskIntoConstraints = false
        cardStackView.addArrangedSubview(qrImageView)
        NSLayoutConstraint.activate([
            qrImageView.widthAnchor.constraint(equalToConstant: 220),
            qrImageView.heightAnchor.constraint(equalToConstant: 220)
        ])

        expiryLabel.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        expiryLabel.textColor = .qrfSecondaryLabel
        expiryLabel.textAlignment = .center
        cardStackView.addArrangedSubview(expiryLabel)

        textLabel.font = UIFont.systemFont(ofSize: 16)
        textLabel.textAlignment = .center
        textLabel.numberOfLines = 0
        cardStackView.addArrangedSubview(textLabel)

        actionsStackView.axis = .horizontal
        actionsStackView.spacing = 16
        actionsStackView.distribution = .fillEqually
        actionsStackView.addArrangedSubview(shareButton)
        actionsStackView.addArrangedSubview(saveButton)
        contentStackView.addArrangedSubview(actionsStackView)
    }

    private func configureContent() {
        qrImageView.image = qrImage
        textLabel.text = qrText
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_TW")
        formatter.dateFormat = "yyyyMMdd HH:mm"
        expiryLabel.text = "有效時間：" + formatter.string(from: expiryDate)
    }

    @objc private func handleShare() {
        guard let image = renderShareImage() else { return }
        let activity = UIActivityViewController(activityItems: [qrText, image], applicationActivities: nil)
        activity.popoverPresentationController?.sourceView = view
        present(activity, animated: true)
    }

    @objc private func handleSave() {
        requestPhotoAccess { [weak self] granted in
            guard let self else { return }
            guard granted else {
                self.showAlert(message: "無法存取相簿，請至設定中開啟權限")
                return
            }
            self.saveImageToLibrary()
        }
    }

    private func saveImageToLibrary() {
        guard let image = renderShareImage() else { return }
        UIImageWriteToSavedPhotosAlbum(image, self, #selector(image(_:didFinishSavingWithError:contextInfo:)), nil)
    }

    @objc private func image(_ image: UIImage, didFinishSavingWithError error: Error?, contextInfo: UnsafeRawPointer?) {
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
        let renderer = UIGraphicsImageRenderer(bounds: cardView.bounds)
        return renderer.image { _ in
            cardView.drawHierarchy(in: cardView.bounds, afterScreenUpdates: true)
        }
    }

    private func makeActionButton(title: String, systemImage: String, backgroundColor: UIColor, selector: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = backgroundColor
        button.layer.cornerRadius = 12
        button.contentEdgeInsets = UIEdgeInsets(top: 12, left: 16, bottom: 12, right: 16)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .semibold)
        if #available(iOS 13.0, *) {
            let image = UIImage(systemName: systemImage)
            button.setImage(image, for: .normal)
            button.tintColor = .white
            button.imageEdgeInsets = UIEdgeInsets(top: 0, left: -6, bottom: 0, right: 6)
        }
        button.addTarget(self, action: selector, for: .touchUpInside)
        return button
    }

    private func requestPhotoAccess(completion: @escaping (Bool) -> Void) {
        let status: PHAuthorizationStatus
        if #available(iOS 14, *) {
            status = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        } else {
            status = PHPhotoLibrary.authorizationStatus()
        }

        let authorized: Bool
        if #available(iOS 14, *) {
            authorized = status == .authorized || status == .limited
        } else {
            authorized = status == .authorized
        }

        if authorized {
            completion(true)
            return
        }

        switch status {
        case .notDetermined:
            if #available(iOS 14, *) {
                PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                    DispatchQueue.main.async {
                        completion(newStatus == .authorized || newStatus == .limited)
                    }
                }
            } else {
                PHPhotoLibrary.requestAuthorization { newStatus in
                    DispatchQueue.main.async {
                        completion(newStatus == .authorized)
                    }
                }
            }
        case .denied, .restricted:
            completion(false)
        @unknown default:
            completion(false)
        }
    }

    static func generateQRCodeImage(from text: String) -> UIImage? {
        QRCodeImageProcessor.generateImage(from: text)
    }
}

private extension UIColor {
    static var qrfSystemBackground: UIColor {
        if #available(iOS 13.0, *) {
            return .systemBackground
        }
        return .white
    }

    static var qrfSecondaryBackground: UIColor {
        if #available(iOS 13.0, *) {
            return .secondarySystemBackground
        }
        return UIColor(white: 0.95, alpha: 1.0)
    }

    static var qrfSeparator: UIColor {
        if #available(iOS 13.0, *) {
            return .separator
        }
        return UIColor(white: 0.85, alpha: 1.0)
    }

    static var qrfSecondaryLabel: UIColor {
        if #available(iOS 13.0, *) {
            return .secondaryLabel
        }
        return .darkGray
    }

    static var qrfPrimaryTint: UIColor {
        if #available(iOS 13.0, *) {
            return .systemBlue
        }
        return .blue
    }

    static var qrfSecondaryTint: UIColor {
        if #available(iOS 13.0, *) {
            return .systemTeal
        }
        return .cyan
    }
}
