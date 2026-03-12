//
//  NotificationViewController.swift
//  NotificationTest
//
//  Created by TYK on 2024/8/28.
//

import UIKit

class NotificationViewController: UIViewController {
    @IBOutlet var typeLabel: UILabel!
    @IBOutlet var descriptionLabel: UILabel!
    @IBOutlet var titleLabel: UILabel!

    var notificationTitle: String?
    var notificationSubtitle: String?
    var notificationType: String?

    override func viewDidLoad() {
        super.viewDidLoad()

        titleLabel.text = notificationTitle
        descriptionLabel.text = notificationSubtitle
        typeLabel.text = notificationType
    }
}
