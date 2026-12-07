import UIKit
import WebKit
import ObjectiveC

/// 网页版地址。换域名只改这里。
private let kHomeURL = "https://xy.yihaiyun.cn/messages"

final class WebViewController: UIViewController {

    private var webView: WKWebView!
    private let refreshControl = UIRefreshControl()
    private var progressBar: UIProgressView!
    private var progressObservation: NSKeyValueObservation?

    /// 站内域名白名单：命中则留在 App 内，其余交给系统浏览器
    private let internalHosts: Set<String> = ["xy.yihaiyun.cn", "192.168.1.14"]

    // MARK: - 生命周期

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        setupWebView()
        setupProgressBar()
        setupRefresh()
        loadHome()
    }

    override var preferredStatusBarStyle: UIStatusBarStyle { .darkContent }

    // MARK: - 构建

    private func setupWebView() {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.websiteDataStore = .default()          // 持久化 cookie / localStorage，登录态不丢
        config.preferences.javaScriptCanOpenWindowsAutomatically = true

        // 让网页识别出跑在壳里，方便做样式微调
        config.applicationNameForUserAgent = "XianYuAssistantIOS/1.0"

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.translatesAutoresizingMaskIntoConstraints = false
        web.isOpaque = false
        web.backgroundColor = .systemBackground
        web.scrollView.backgroundColor = .systemBackground

        view.addSubview(web)
        NSLayoutConstraint.activate([
            web.topAnchor.constraint(equalTo: view.topAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        self.webView = web
    }

    private func setupProgressBar() {
        let bar = UIProgressView(progressViewStyle: .bar)
        bar.progressTintColor = UIColor(red: 0.05, green: 0.52, blue: 1.0, alpha: 1)
        bar.trackTintColor = .clear
        bar.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 2)
        ])
        progressBar = bar

        progressObservation = webView.observe(\.estimatedProgress, options: [.new]) { [weak self] web, _ in
            guard let self = self else { return }
            let p = Float(web.estimatedProgress)
            self.progressBar.setProgress(p, animated: true)
            self.progressBar.isHidden = p >= 1.0
        }
    }

    private func setupRefresh() {
        refreshControl.tintColor = .secondaryLabel
        refreshControl.addTarget(self, action: #selector(onRefresh), for: .valueChanged)
        webView.scrollView.refreshControl = refreshControl
    }

    // MARK: - 动作

    private func loadHome() {
        guard let url = URL(string: kHomeURL) else { return }
        webView.load(URLRequest(url: url))
    }

    @objc private func onRefresh() {
        if webView.url == nil {
            loadHome()
        } else {
            webView.reload()
        }
    }

    private func isInternal(_ url: URL) -> Bool {
        guard let host = url.host else { return false }
        return internalHosts.contains(host)
    }
}

// MARK: - 导航

extension WebViewController: WKNavigationDelegate {

    func webView(_ webView: WKWebView,
                 decidePolicyFor navigationAction: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = navigationAction.request.url else {
            decisionHandler(.allow)
            return
        }
        // http/https 且属于本站 → 留在 App 内
        if let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
            if isInternal(url) {
                decisionHandler(.allow)
            } else {
                UIApplication.shared.open(url)
                decisionHandler(.cancel)
            }
            return
        }
        // tel: mailto: weixin: 等交给系统
        UIApplication.shared.open(url)
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        refreshControl.endRefreshing()
        progressBar.isHidden = true
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        refreshControl.endRefreshing()
    }

    func webView(_ webView: WKWebView,
                 didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        refreshControl.endRefreshing()
        let ns = error as NSError
        // 断网时给个可点的兜底，而不是白屏
        guard ns.code != NSURLErrorCancelled else { return }
        let html = """
        <html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>body{font-family:-apple-system;display:flex;flex-direction:column;
        align-items:center;justify-content:center;height:100vh;margin:0;color:#666}
        h3{font-weight:600;color:#333}p{font-size:14px}</style></head>
        <body><h3>连不上服务器</h3><p>检查网络后下拉刷新</p></body></html>
        """
        webView.loadHTMLString(html, baseURL: nil)
    }
}

// MARK: - 文件选择 / 弹窗

extension WebViewController: WKUIDelegate {

    /// 处理 <input type="file">，网页里的「图片」「截图」按钮会走到这里
    func webView(_ webView: WKWebView,
                 runOpenPanelWith parameters: WKOpenPanelParameters,
                 initiatedByFrame frame: WKFrameInfo,
                 completionHandler: @escaping ([URL]?) -> Void) {
        let sheet = UIAlertController(title: "选择图片", message: nil, preferredStyle: .actionSheet)

        if UIImagePickerController.isSourceTypeAvailable(.camera) {
            sheet.addAction(UIAlertAction(title: "拍照", style: .default) { [weak self] _ in
                self?.presentPicker(source: .camera, completion: completionHandler)
            })
        }
        sheet.addAction(UIAlertAction(title: "从相册选择", style: .default) { [weak self] _ in
            self?.presentPicker(source: .photoLibrary, completion: completionHandler)
        })
        sheet.addAction(UIAlertAction(title: "取消", style: .cancel) { _ in
            completionHandler(nil)
        })

        // iPad 上 actionSheet 需要锚点
        if let pop = sheet.popoverPresentationController {
            pop.sourceView = view
            pop.sourceRect = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 0, height: 0)
            pop.permittedArrowDirections = []
        }
        present(sheet, animated: true)
    }

    private func presentPicker(source: UIImagePickerController.SourceType,
                               completion: @escaping ([URL]?) -> Void) {
        let picker = UIImagePickerController()
        picker.sourceType = source
        picker.delegate = self
        objc_setAssociatedObject(picker, &kFileCompletionKey, completion, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
        present(picker, animated: true)
    }

    /// 网页用 window.alert / confirm 时，系统会自动处理；这里只兜底 target=_blank
    func webView(_ webView: WKWebView,
                 createWebViewWith configuration: WKWebViewConfiguration,
                 for navigationAction: WKNavigationAction,
                 windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = navigationAction.request.url {
            if isInternal(url) {
                webView.load(URLRequest(url: url))
            } else {
                UIApplication.shared.open(url)
            }
        }
        return nil
    }
}

// MARK: - 相册/相机回调

private var kFileCompletionKey: UInt8 = 0

extension WebViewController: UIImagePickerControllerDelegate, UINavigationControllerDelegate {

    func imagePickerController(_ picker: UIImagePickerController,
                               didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
        let completion = objc_getAssociatedObject(picker, &kFileCompletionKey) as? ([URL]?) -> Void

        var image: UIImage?
        if let edited = info[.editedImage] as? UIImage {
            image = edited
        } else if let original = info[.originalImage] as? UIImage {
            image = original
        }

        picker.dismiss(animated: true) { [weak self] in
            guard let self = self, let img = image else {
                completion?(nil)
                return
            }
            // 压到 1600px 以内再存，避免上传几十兆
            let resized = self.resize(img, maxSide: 1600)
            let url = self.writeTempJPEG(resized, quality: 0.85)
            completion?(url.map { [$0] })
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        let completion = objc_getAssociatedObject(picker, &kFileCompletionKey) as? ([URL]?) -> Void
        picker.dismiss(animated: true) { completion?(nil) }
    }

    private func resize(_ image: UIImage, maxSide: CGFloat) -> UIImage {
        let w = image.size.width, h = image.size.height
        let longest = max(w, h)
        guard longest > maxSide else { return image }
        let scale = maxSide / longest
        let size = CGSize(width: w * scale, height: h * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    private func writeTempJPEG(_ image: UIImage, quality: CGFloat) -> URL? {
        guard let data = image.jpegData(compressionQuality: quality) else { return nil }
        let name = "xy_\(Int(Date().timeIntervalSince1970 * 1000)).jpg"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }
}
