//
//  TokenHelper.swift
//  NotificationTest
//
//  Created by TYK on 2025/9/30.
//

import UIKit

// MARK: - Singleton：集中存 Token + 彈出 Sheet
final class TokenHelper {
    static let shared = TokenHelper()

    private enum StorageKey {
        static let apnsToken = "notificationTest.apnsToken"
        static let fcmToken = "notificationTest.fcmToken"
    }

    private let defaults: UserDefaults

    /// These are registration identifiers rather than user credentials. Keeping the
    /// latest values across a relaunch makes it practical to copy them into the
    /// test console without having to wait for a new registration callback.
    var apnsToken: String? {
        didSet { store(apnsToken, forKey: StorageKey.apnsToken) }
    }

    var fcmToken: String? {
        didSet { store(fcmToken, forKey: StorageKey.fcmToken) }
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        apnsToken = defaults.string(forKey: StorageKey.apnsToken)
        fcmToken = defaults.string(forKey: StorageKey.fcmToken)
    }

    private func store(_ token: String?, forKey key: String) {
        if let token, !token.isEmpty {
            defaults.set(token, forKey: key)
        } else {
            defaults.removeObject(forKey: key)
        }
    }

    func presentTokenSheet(from presenter: UIViewController) {
        let vc = TokenSheetViewController(apnsToken: apnsToken, fcmToken: fcmToken)
        if let sheet = vc.sheetPresentationController {
            sheet.detents = [.medium(), .large()]
            sheet.prefersGrabberVisible = true
            sheet.prefersScrollingExpandsWhenScrolledToEdge = true
            sheet.selectedDetentIdentifier = .medium
            sheet.largestUndimmedDetentIdentifier = nil
        } else {
            // iOS 14 或更早版本（若需要支援，退而求其次用全螢幕）
            vc.modalPresentationStyle = .fullScreen
        }
        presenter.present(vc, animated: true)
    }
}

// MARK: - TokenSheet：底部彈出面板
final class TokenSheetViewController: UIViewController {

    private let apnsToken: String?
    private let fcmToken: String?

    // UI
    private let titleLabel = UILabel()
    private let textView = UITextView()
    private let copyAPNsButton = UIButton(type: .system)
    private let copyFCMButton  = UIButton(type: .system)
    private let copyAllButton  = UIButton(type: .system)
    private let shareButton    = UIButton(type: .system)
    private let exportButton   = UIButton(type: .system)
    private let closeButton    = UIButton(type: .system)

    init(apnsToken: String?, fcmToken: String?) {
        self.apnsToken = apnsToken
        self.fcmToken  = fcmToken
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .pageSheet
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .systemBackground
        setupHeader()
        setupTextView()
        setupButtons()
        layoutUI()
        renderTokens()
    }

    private func setupHeader() {
        titleLabel.text = "推播 Token"
        titleLabel.font = .boldSystemFont(ofSize: 20)
        titleLabel.textAlignment = .center
        titleLabel.adjustsFontForContentSizeCategory = true
    }

    private func setupTextView() {
        textView.isEditable = false
        textView.isScrollEnabled = true
        textView.alwaysBounceVertical = true
        textView.backgroundColor = .secondarySystemBackground
        textView.layer.cornerRadius = 12
        textView.textContainerInset = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        textView.textContainer.lineBreakMode = .byCharWrapping
        textView.textContainer.lineFragmentPadding = 0
        textView.adjustsFontForContentSizeCategory = true
        textView.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        textView.accessibilityIdentifier = "TokenSheetTextView"
    }

    private func setupButtons() {
        // 統一樣式
        [copyAPNsButton, copyFCMButton, copyAllButton, shareButton, exportButton, closeButton].forEach { btn in
            btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
            btn.layer.cornerRadius = 10
            btn.backgroundColor = .tertiarySystemBackground
            btn.contentEdgeInsets = UIEdgeInsets(top: 10, left: 12, bottom: 10, right: 12)
        }
        copyAPNsButton.setTitle("複製 APNs", for: .normal)
        copyFCMButton.setTitle("複製 FCM", for: .normal)
        copyAllButton.setTitle("複製全部", for: .normal)
        shareButton.setTitle("分享純文字", for: .normal)
        exportButton.setTitle("匯出文字檔", for: .normal)
        closeButton.setTitle("關閉", for: .normal)

        copyAPNsButton.addTarget(self, action: #selector(copyAPNs), for: .touchUpInside)
        copyFCMButton.addTarget(self, action: #selector(copyFCM), for: .touchUpInside)
        copyAllButton.addTarget(self, action: #selector(copyAll), for: .touchUpInside)
        shareButton.addTarget(self, action: #selector(shareText), for: .touchUpInside)
        exportButton.addTarget(self, action: #selector(exportFile), for: .touchUpInside)
        closeButton.addTarget(self, action: #selector(closeSheet), for: .touchUpInside)
    }

    private func layoutUI() {
        let buttonGrid = UIStackView(arrangedSubviews: [
            makeHorizontalRow(copyAPNsButton, copyFCMButton),
            makeHorizontalRow(copyAllButton, shareButton),
            makeHorizontalRow(exportButton, closeButton)
        ])
        buttonGrid.axis = .vertical
        buttonGrid.spacing = 8
        buttonGrid.distribution = .fillEqually

        let container = UIStackView(arrangedSubviews: [titleLabel, textView, buttonGrid])
        container.axis = .vertical
        container.spacing = 12
        container.alignment = .fill

        view.addSubview(container)
        container.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            container.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: 16),
            container.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor, constant: -16),
            container.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            container.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -12),

            textView.heightAnchor.constraint(greaterThanOrEqualToConstant: 180)
        ])
    }

    private func makeHorizontalRow(_ left: UIView, _ right: UIView) -> UIStackView {
        let row = UIStackView(arrangedSubviews: [left, right])
        row.axis = .horizontal
        row.spacing = 8
        row.distribution = .fillEqually
        return row
    }

    private func renderTokens() {
        let apns = apnsToken ?? "尚未取得 APNs Token"
        let fcm  = fcmToken  ?? "尚未取得 FCM Token"

        let body = NSMutableAttributedString()
        let monoFont = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)

        body.append(NSAttributedString(
            string: "APNs Token\n",
            attributes: [.font: UIFont.boldSystemFont(ofSize: 15),
                         .foregroundColor: UIColor.systemBlue]
        ))
        body.append(NSAttributedString(
            string: apns + "\n\n",
            attributes: [.font: monoFont, .foregroundColor: UIColor.label]
        ))
        body.append(NSAttributedString(
            string: "FCM Token\n",
            attributes: [.font: UIFont.boldSystemFont(ofSize: 15),
                         .foregroundColor: UIColor.systemGreen]
        ))
        body.append(NSAttributedString(
            string: fcm,
            attributes: [.font: monoFont, .foregroundColor: UIColor.label]
        ))

        textView.attributedText = body
    }

    // MARK: - Actions
    @objc private func copyAPNs() {
        UIPasteboard.general.string = apnsToken ?? "尚未取得 APNs Token"
        toast("APNs 已複製")
    }
    @objc private func copyFCM() {
        UIPasteboard.general.string = fcmToken ?? "尚未取得 FCM Token"
        toast("FCM 已複製")
    }
    @objc private func copyAll() {
        let content = combinedPlainText()
        UIPasteboard.general.string = content
        toast("已複製全部")
    }
    @objc private func shareText() {
        let content = combinedPlainText()
        let activity = UIActivityViewController(activityItems: [content], applicationActivities: nil)
        presentActivity(activity)
    }
    @objc private func exportFile() {
        let url = makeTempTXTFile(with: combinedPlainText())
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        presentActivity(activity)
    }
    @objc private func closeSheet() {
        dismiss(animated: true)
    }

    // MARK: - Helpers
    private func combinedPlainText() -> String {
        let apns = apnsToken ?? "尚未取得 APNs Token"
        let fcm  = fcmToken  ?? "尚未取得 FCM Token"
        return """
        APNs Token:
        \(apns)

        FCM Token:
        \(fcm)
        """
    }

    private func presentActivity(_ activity: UIActivityViewController) {
        if let pop = activity.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
            pop.permittedArrowDirections = []
        }
        present(activity, animated: true)
    }

    private func makeTempTXTFile(with text: String) -> URL {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_TW")
        fmt.dateFormat = "yyyyMMdd_HHmmss"
        let fileName = "PushTokens_\(fmt.string(from: Date())).txt"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(fileName)
        try? (text.data(using: .utf8) ?? Data()).write(to: url, options: .atomic)
        return url
    }

    private func toast(_ message: String) {
        let label = PaddingLabel()
        label.text = message
        label.font = .systemFont(ofSize: 13, weight: .semibold)
        label.textColor = .white
        label.backgroundColor = UIColor.label.withAlphaComponent(0.8)
        label.layer.cornerRadius = 8
        label.layer.masksToBounds = true
        label.textAlignment = .center
        label.alpha = 0
        view.addSubview(label)
        label.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            label.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            label.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        ])
        UIView.animate(withDuration: 0.2, animations: { label.alpha = 1 }) { _ in
            UIView.animate(withDuration: 0.25, delay: 1.0, options: .curveEaseInOut, animations: {
                label.alpha = 0
            }, completion: { _ in label.removeFromSuperview() })
        }
    }
}

// 小小的帶內距 Label，做簡易 Toast 用
final class PaddingLabel: UILabel {
    var inset = UIEdgeInsets(top: 6, left: 10, bottom: 6, right: 10)
    override func drawText(in rect: CGRect) {
        super.drawText(in: rect.inset(by: inset))
    }
    override var intrinsicContentSize: CGSize {
        let size = super.intrinsicContentSize
        return CGSize(width: size.width + inset.left + inset.right,
                      height: size.height + inset.top + inset.bottom)
    }
}
