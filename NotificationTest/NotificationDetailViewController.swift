//
//  NotificationDetailViewController.swift
//  NotificationTest
//
//  Created by TYK on 2024/11/27.
//

import UIKit
import WebKit

class NotificationDetailViewController: UIViewController {
    
    // MARK: - Properties
    private let notificationData: NotificationUserInfo
    private let webView: WKWebView
    private let textView: UITextView
    private let loadingIndicator: UIActivityIndicatorView
    
    // MARK: - Initialization
    init(notificationData: NotificationUserInfo) {
        self.notificationData = notificationData
        
        // Initialize WebView with configuration
        let webConfiguration = WKWebViewConfiguration()
        self.webView = WKWebView(frame: .zero, configuration: webConfiguration)
        
        // Initialize TextView
        self.textView = UITextView()
        
        // Initialize loading indicator
        self.loadingIndicator = UIActivityIndicatorView(style: .large)
        
        super.init(nibName: nil, bundle: nil)
    }
    
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    // MARK: - Lifecycle Methods
    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
        setupWebView()
        loadContent()
    }
    
    // MARK: - UI Setup
    private func setupUI() {
        view.backgroundColor = .systemBackground
        title = "Notification Details"
        
        // Add WebView
        webView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(webView)
        
        // Add TextView
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.isEditable = false
        textView.font = .systemFont(ofSize: 14)
        textView.backgroundColor = .secondarySystemBackground
        view.addSubview(textView)
        
        // Add loading indicator
        loadingIndicator.translatesAutoresizingMaskIntoConstraints = false
        loadingIndicator.hidesWhenStopped = true
        view.addSubview(loadingIndicator)
        
        // Setup constraints
        NSLayoutConstraint.activate([
            // WebView constraints - top half
            webView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            webView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.5),
            
            // TextView constraints - bottom half
            textView.topAnchor.constraint(equalTo: webView.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            textView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            
            // Loading indicator constraints
            loadingIndicator.centerXAnchor.constraint(equalTo: webView.centerXAnchor),
            loadingIndicator.centerYAnchor.constraint(equalTo: webView.centerYAnchor)
        ])
    }
    
    private func setupWebView() {
        webView.navigationDelegate = self
        webView.allowsBackForwardNavigationGestures = true
    }
    
    // MARK: - Content Loading
    private func loadContent() {
        // Load URL in WebView
        if let url = URL(string: notificationData.directUrl) {
            let request = URLRequest(url: url)
            loadingIndicator.startAnimating()
            webView.load(request)
        }
        
        // Set notification data in TextView
        textView.text = notificationData.description
    }
}

// MARK: - WKNavigationDelegate
extension NotificationDetailViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadingIndicator.stopAnimating()
    }
    
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        loadingIndicator.stopAnimating()
        // Handle error
        let alert = UIAlertController(title: "Error",
                                    message: "Failed to load webpage: \(error.localizedDescription)",
                                    preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "OK", style: .default))
        present(alert, animated: true)
    }
}
