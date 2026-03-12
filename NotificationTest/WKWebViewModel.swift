//
//  WKWebViewModel.swift
//  NotificationTest
//
//  Created by TYK on 2024/11/28.
//

import Foundation
import WebKit

//
enum JSHandler: String, CaseIterable {
    case touchID
    case shareText
    case setSettings
    case test
    case webViewReload
    case addProfile
    case copyText
    case getAccount
    case gotoBrowser
    case gotoBrowserByEc
    case getNativeOTP
    case doMIDService
    case getCardList
    case saveSid
    case deleteSid
    case closeApp = "CloseAPP"
}

//
enum JavaScriptMethod {
    case getNativeInfo(String, String)
    case setDeviceInfo(String)
    case setSettings(String)
    case setUrlParameters(String)
    
    var script: String {
        switch self {
        case .getNativeInfo(let method, let jsonString):
            return "getNativeInfo(\'\(method)\',\"\(jsonString)\")"
        case .setDeviceInfo(let info):
            return "WebMethod_setDeviceInfo(\"\(info)\")"
        case .setSettings(let settings):
            return "WebMethod_setSettings(\"\(settings)\")"
        case .setUrlParameters(let parameters):
            return "WebMethod_setUrlParameters(\"\(parameters)\")"
        }
    }
}


class WKWebViewModel: NSObject {
    weak var delegate: WebViewModelDelegate?
    public private(set) var isLoading: Bool = false {
        didSet {
            if isLoading {
                delegate?.webViewModelDidStartLoading(self)
            } else {
                delegate?.webViewModelDidFinishLoading(self)
            }
        }
    }
    
    func setLoading(_ loading: Bool) {
        isLoading = loading
    }
    
    func createWebConfiguration() -> WKWebViewConfiguration {
        let configuration = WKWebViewConfiguration()
        let userContentController = WKUserContentController()
                
        // Register all JavaScript handlers using enum
        for handler in JSHandler.allCases {
            userContentController.add(self, name: handler.rawValue)
        }
                
        configuration.userContentController = userContentController
        return configuration
    }
    
    func clearCache() {
        let dataStore = WKWebsiteDataStore.default()
        dataStore.fetchDataRecords(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes()) { records in
            for record in records {
                WKWebsiteDataStore.default().removeData(ofTypes: record.dataTypes, for: [record]) {
                    print("Cache cleared: \(record)")
                }
            }
        }
    }
        
    func executeJavaScript(_ script: String, in webView: WKWebView, completion: ((Any?, Error?) -> Void)? = nil) {
        webView.evaluateJavaScript(script) { result, error in
            if let error = error {
                self.delegate?.webViewModel(self, didReceiveError: error)
            }
            completion?(result, error)
        }
    }
}

// MARK: - WKScriptMessageHandler

extension WKWebViewModel: WKScriptMessageHandler {
    func userContentController(_ userContentController: WKUserContentController,
                               didReceive message: WKScriptMessage)
    {
        guard let handler = JSHandler(rawValue: message.name) else { return }
            
        switch handler {
        case .touchID:
            handleTouchID(message.body)
        case .shareText:
            handleShareText(message.body)
        case .setSettings:
            handleSetSettings(message.body)
        case .webViewReload:
            delegate?.webViewModelShouldReload(self)
        case .addProfile:
            handleAddProfile(message.body)
        case .copyText:
            handleCopyText(message.body)
        case .getAccount:
            handleGetAccount(message.body)
        case .gotoBrowser:
            handleGotoBrowser(message.body)
        case .gotoBrowserByEc:
            handleGotoBrowserByEc(message.body)
        case .getNativeOTP:
            handleGetNativeOTP(message.body)
        case .doMIDService:
            handleDoMIDService(message.body)
        case .getCardList:
            handleGetCardList(message.body)
        case .saveSid:
            handleSaveSid(message.body)
        case .deleteSid:
            handleDeleteSid(message.body)
        case .closeApp:
            delegate?.webViewModelShouldCloseApp(self)
        case .test:
            break // Handle test case if needed
        }
    }
    
    // Handler implementations
    private func handleTouchID(_ body: Any) {}
    
    private func handleShareText(_ body: Any) {}
    
    private func handleSetSettings(_ body: Any) {}
    
    private func handleAddProfile(_ body: Any) {}
    
    private func handleCopyText(_ body: Any) {}
    
    private func handleGetAccount(_ body: Any) {}

    private func handleGotoBrowser(_ body: Any) {}

    private func handleGotoBrowserByEc(_ body: Any) {}
    
    private func handleGetNativeOTP(_ body: Any) {}

    private func handleDoMIDService(_ body: Any) {}

    private func handleGetCardList(_ body: Any) {}

    private func handleSaveSid(_ body: Any) {}

    private func handleDeleteSid(_ body: Any) {}
}
