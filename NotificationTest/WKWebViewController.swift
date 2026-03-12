//
//  WKWebViewController.swift
//  NotificationTest
//
//  Created by TYK on 2024/11/28.
//

import UIKit
import WebKit

protocol WebViewModelDelegate: AnyObject {
    func webViewModelDidStartLoading(_ viewModel: WKWebViewModel)
    func webViewModelDidFinishLoading(_ viewModel: WKWebViewModel)
    func webViewModel(_ viewModel: WKWebViewModel, didUpdateTitle title: String)
    func webViewModel(_ viewModel: WKWebViewModel, didReceiveError error: Error)
    func webViewModelShouldReload(_ viewModel: WKWebViewModel)
    func webViewModelShouldCloseApp(_ viewModel: WKWebViewModel)
}

class WKWebViewController: UIViewController {
    private let viewModel: WKWebViewModel
    private var webView: WKWebView!
    private let appBrightness = UIScreen.main.brightness
    private var webviewLoaddown = false
    
    init(viewModel: WKWebViewModel) {
        self.viewModel = viewModel
        super.init(nibName: nil, bundle: nil)
        self.viewModel.delegate = self
    }
    
    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }
    
    override func viewDidLoad() {
        super.viewDidLoad()
        setupWebView()
        loadInitialContent()
        
        // Hide navigation bar
        navigationController?.setNavigationBarHidden(true, animated: false)
        
        // Clear cache
        viewModel.clearCache()
    }
    
    private func setupWebView() {
        let configuration = viewModel.createWebConfiguration()
        webView = WKWebView(frame: view.bounds, configuration: configuration)
        configureWebView()
        view.addSubview(webView)
    }
        
    private func configureWebView() {
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.scrollView.delegate = self
            
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 133/255, green: 227/255, blue: 222/255, alpha: 1)
            
        configureScrollView()
        configureAutoLayout()
    }
        
    private func configureScrollView() {
        webView.scrollView.alwaysBounceVertical = true
        webView.scrollView.showsVerticalScrollIndicator = false
        webView.scrollView.bouncesZoom = false
        webView.scrollView.bounces = false
            
        if #available(iOS 11.0, *) {
            webView.scrollView.contentInsetAdjustmentBehavior = .never
        }
    }
        
    private func configureAutoLayout() {
        webView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    }
    
    private func loadInitialContent() {
        if let url = URL(string: "http://54.64.169.184:8080/api/v1/auth/login") {
            let request = URLRequest(url: url)
            webView.load(request)
        }
    }
}

extension WKWebViewController: WKNavigationDelegate {
    func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
        viewModel.setLoading(false)
        webviewLoaddown = true
    }
    
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        viewModel.setLoading(false) // Use the new setter method
        viewModel.delegate?.webViewModel(viewModel, didUpdateTitle: webView.title ?? "")
    }
    
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        viewModel.setLoading(false)
        viewModel.delegate?.webViewModel(viewModel, didReceiveError: error)
    }
    
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

extension WKWebViewController: WKUIDelegate, UIScrollViewDelegate {}

extension WKWebViewController: WebViewModelDelegate {
    func webViewModelDidStartLoading(_ viewModel: WKWebViewModel) {}
    
    func webViewModelDidFinishLoading(_ viewModel: WKWebViewModel) {}
    
    func webViewModel(_ viewModel: WKWebViewModel, didUpdateTitle title: String) {}
    
    func webViewModel(_ viewModel: WKWebViewModel, didReceiveError error: any Error) {}
    
    func webViewModelShouldReload(_ viewModel: WKWebViewModel) {
        webView.reload()
    }
    
    func webViewModelShouldCloseApp(_ viewModel: WKWebViewModel) {}
}
