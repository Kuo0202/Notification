//
//  NotificationViewController.swift
//  NotificationContentExtension
//
//  Created by TYK on 2025/1/20.
//

import Gifu
import Kingfisher
import UIKit
import UserNotifications
import UserNotificationsUI

class NotificationViewController: UIViewController, UNNotificationContentExtension {
    private let imageView: GIFImageView = {
        let iv = GIFImageView()
        iv.contentMode = .scaleAspectFit
        iv.translatesAutoresizingMaskIntoConstraints = false
        return iv
    }()

    private let timerLabel: UILabel = {
        let label = UILabel()
        label.textAlignment = .center
        label.font = .systemFont(ofSize: 20, weight: .bold)
        label.translatesAutoresizingMaskIntoConstraints = false
        return label
    }()

    private var timer: Timer?
    private var remainingSeconds: Int = -1
    private var currentNotificationId: String?

    override func viewDidLoad() {
        super.viewDidLoad()

        setupUI()
    }

    func setupUI() {
        view.addSubview(imageView)
        view.addSubview(timerLabel)

        NSLayoutConstraint.activate([
            imageView.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            imageView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            imageView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            imageView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.6),

            timerLabel.topAnchor.constraint(equalTo: imageView.bottomAnchor, constant: 8),
            timerLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            timerLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8),
            timerLabel.bottomAnchor.constraint(equalTo: view.bottomAnchor, constant: -8)
        ])
    }

    func didReceive(_ notification: UNNotification) {
        // 儲存通知 ID
        currentNotificationId = notification.request.identifier

        if let secondsString = notification.request.content.userInfo["unsendSeconds"] as? String,
           let seconds = Int(secondsString)
        {
            remainingSeconds = seconds
        }

        if let imageURLString = notification.request.content.userInfo["imageURL"] as? String,
           let imageURL = URL(string: imageURLString)
        {
            imageView.animate(withGIFURL: imageURL) {}
            // 使用 Kingfisher 下載並顯示圖片
//            imageView.kf.setImage(
//                with: imageURL,
//                options: [
//                    .processor(DownsamplingImageProcessor(size: imageView.bounds.size)),
//                    .scaleFactor(UIScreen.main.scale),
//                    .cacheOriginalImage
//                ]
//            )
        }

        // 開始倒數計時
        startTimer()
    }

    private func startTimer() {
        // 設定初始顯示
        updateTimerLabel()

        // 創建並啟動計時器
        timer = Timer.scheduledTimer(
            timeInterval: 1.0,
            target: self,
            selector: #selector(updateTimer),
            userInfo: nil,
            repeats: true
        )
    }

    @objc private func updateTimer() {
        if remainingSeconds > 0 {
            remainingSeconds -= 1
            updateTimerLabel()
        } else {
            timer?.invalidate()
            timer = nil

            //
            if let originalNotificationId = currentNotificationId {
                UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [originalNotificationId])
            }
        }
    }

    private func updateTimerLabel() {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        timerLabel.text = String(format: "%02d:%02d", minutes, seconds)
    }

    // MARK: - Cleanup

    deinit {
        timer?.invalidate()
        timer = nil
    }
}
