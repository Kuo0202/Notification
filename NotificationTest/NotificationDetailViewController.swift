//
//  NotificationDetailViewController.swift
//  NotificationTest
//
//  Created by TYK on 2024/11/27.
//

import UIKit

final class NotificationDetailViewController: UIViewController {
    private let userInfo: [AnyHashable: Any]
    private let textView = UITextView()

    init(userInfo: [AnyHashable: Any]) {
        self.userInfo = userInfo
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "原始推播資料"

        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.isEditable = false
        textView.isSelectable = true
        textView.alwaysBounceVertical = true
        textView.font = .monospacedSystemFont(ofSize: 13, weight: .regular)
        textView.backgroundColor = .secondarySystemBackground
        textView.textColor = .label
        textView.textContainerInset = UIEdgeInsets(top: 16, left: 16, bottom: 24, right: 16)
        textView.text = rawPayloadText()
        view.addSubview(textView)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
        ])

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            image: UIImage(systemName: "doc.on.doc"),
            style: .plain,
            target: self,
            action: #selector(copyRawPayload)
        )
    }

    /// No payload keys are mapped or interpreted here. This only changes the
    /// dictionary key type into String so it can be encoded as displayable JSON.
    private func rawPayloadText() -> String {
        let jsonObject = Dictionary(uniqueKeysWithValues: userInfo.map { key, value in
            (String(describing: key), value)
        })

        guard JSONSerialization.isValidJSONObject(jsonObject),
              let jsonData = try? JSONSerialization.data(
                  withJSONObject: jsonObject,
                  options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]),
              let text = String(data: jsonData, encoding: .utf8)
        else {
            return String(describing: userInfo)
        }

        return text
    }

    @objc private func copyRawPayload() {
        UIPasteboard.general.string = textView.text
    }
}
