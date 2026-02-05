import Cocoa
import UserNotifications
import AVFoundation
import Vision

class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - Properties
    var floatingWindow: NSWindow!
    var eyeLabel: NSTextField!
    var timeLabel: NSTextField!
    var statusLabel: NSTextField!
    var timer: Timer?

    // 摄像头
    var captureSession: AVCaptureSession?
    var videoOutput: AVCaptureVideoDataOutput?
    var faceDetectionRequest: VNDetectFaceRectanglesRequest?
    var isUserPresent = true
    var lastFaceDetectedTime: Date = Date()
    var userLeftTime: Date?  // 记录离开时间
    var faceCheckTimer: Timer?

    // 离开多久才算真正休息（秒）
    let resetThreshold: Int = 30

    // 设置
    let workDuration: Int = 20 * 60  // 20分钟
    let breakDuration: Int = 20      // 20秒
    var remainingSeconds: Int = 20 * 60
    var isOnBreak = false
    var isPaused = false
    var soundEnabled = true

    // 眼睛表情：每5分钟换一个（20分钟/4个=5分钟）
    let eyeEmojis = ["😃", "🙂", "😐", "🥱"]

    // 休息提示语
    let breakTips = [
        "👀 眺望远方，放松眼睛",
        "🚶 站起来走一走",
        "💧 去喝杯水吧",
        "👁️ 多眨眨眼睛",
        "🙆 伸展一下身体",
        "🌿 看看窗外的绿色",
        "😌 闭眼深呼吸",
        "🧘 放松肩颈"
    ]

    // MARK: - App Lifecycle
    func applicationDidFinishLaunching(_ notification: Notification) {
        setupFloatingWindow()
        setupCamera()
        startTimer()
        startFaceCheckTimer()
        requestNotificationPermission()
    }

    func applicationWillTerminate(_ notification: Notification) {
        captureSession?.stopRunning()
    }

    // MARK: - Setup Camera
    func setupCamera() {
        captureSession = AVCaptureSession()
        captureSession?.sessionPreset = .low  // 低分辨率足够检测人脸

        guard let camera = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: camera) else {
            print("无法访问摄像头")
            return
        }

        if captureSession?.canAddInput(input) == true {
            captureSession?.addInput(input)
        }

        videoOutput = AVCaptureVideoDataOutput()
        videoOutput?.setSampleBufferDelegate(self, queue: DispatchQueue(label: "faceDetection"))

        if captureSession?.canAddOutput(videoOutput!) == true {
            captureSession?.addOutput(videoOutput!)
        }

        // 人脸检测请求
        faceDetectionRequest = VNDetectFaceRectanglesRequest { [weak self] request, error in
            self?.handleFaceDetection(request: request, error: error)
        }

        // 在后台启动摄像头
        DispatchQueue.global(qos: .background).async { [weak self] in
            self?.captureSession?.startRunning()
        }
    }

    func handleFaceDetection(request: VNRequest, error: Error?) {
        guard let results = request.results as? [VNFaceObservation] else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }

            if results.isEmpty {
                // 没有检测到人脸
                if self.isUserPresent {
                    // 用户刚离开
                    let timeSinceLastFace = Date().timeIntervalSince(self.lastFaceDetectedTime)
                    if timeSinceLastFace > 3 {  // 3秒没检测到才算离开
                        self.isUserPresent = false
                        self.userLeft()
                    }
                }
            } else {
                // 检测到人脸
                self.lastFaceDetectedTime = Date()
                if !self.isUserPresent {
                    // 用户刚回来
                    self.isUserPresent = true
                    self.userReturned()
                }
            }
        }
    }

    func userLeft() {
        // 用户离开，记录时间
        if !isOnBreak && !isPaused {
            userLeftTime = Date()
            statusLabel.stringValue = "🚶 离开中"
            statusLabel.textColor = NSColor.orange
        }
    }

    func userReturned() {
        // 用户回来
        if !isOnBreak {
            var statusText = "👁 工作中"
            if let leftTime = userLeftTime {
                let awayDuration = Int(Date().timeIntervalSince(leftTime))
                if awayDuration >= resetThreshold {
                    // 离开超过30秒，重置计时
                    remainingSeconds = workDuration
                    statusText = "👁 已重置"
                }
                // 离开不到30秒，继续计时（不需要特别处理）
            }
            userLeftTime = nil

            // 确保时间不会是负数或0（防止立即触发休息）
            if remainingSeconds <= 0 {
                remainingSeconds = workDuration
            }

            updateDisplay()
            statusLabel.stringValue = statusText
            statusLabel.textColor = NSColor.systemGreen

            // 2秒后恢复正常显示
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self = self, !self.isOnBreak, !self.isPaused else { return }
                self.statusLabel.stringValue = "👁 工作中"
            }
        }
    }

    func startFaceCheckTimer() {
        // 每秒检查一次状态
        faceCheckTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }

            if self.isOnBreak && self.isUserPresent {
                // 休息时还在看屏幕，不减少计时
                self.statusLabel.stringValue = "👀 别看屏幕！"
                self.statusLabel.textColor = NSColor.red
            } else if self.isOnBreak && !self.isUserPresent {
                // 休息时没看屏幕，正常计时
                self.statusLabel.stringValue = "😌 休息中"
                self.statusLabel.textColor = NSColor.systemGreen
            }
        }
    }

    // MARK: - Setup Window
    func setupFloatingWindow() {
        let windowWidth: CGFloat = 80
        let windowHeight: CGFloat = 105

        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let windowX = screenFrame.maxX - windowWidth - 10
        let windowY = screenFrame.maxY - windowHeight - 10

        let windowRect = NSRect(x: windowX, y: windowY, width: windowWidth, height: windowHeight)

        floatingWindow = NSWindow(
            contentRect: windowRect,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )

        floatingWindow.level = .floating
        floatingWindow.isOpaque = false
        floatingWindow.backgroundColor = .clear
        floatingWindow.hasShadow = true
        floatingWindow.isMovableByWindowBackground = true

        let contentView = NSView(frame: NSRect(x: 0, y: 0, width: windowWidth, height: windowHeight))
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.85).cgColor
        contentView.layer?.cornerRadius = 12

        // 眼睛表情
        eyeLabel = NSTextField(frame: NSRect(x: 0, y: 45, width: windowWidth, height: 45))
        eyeLabel.stringValue = "😃"
        eyeLabel.isEditable = false
        eyeLabel.isBordered = false
        eyeLabel.backgroundColor = .clear
        eyeLabel.alignment = .center
        eyeLabel.font = NSFont.systemFont(ofSize: 36)
        contentView.addSubview(eyeLabel)

        // 时间标签
        timeLabel = NSTextField(frame: NSRect(x: 0, y: 25, width: windowWidth, height: 20))
        timeLabel.stringValue = "20:00"
        timeLabel.isEditable = false
        timeLabel.isBordered = false
        timeLabel.backgroundColor = .clear
        timeLabel.textColor = .white
        timeLabel.alignment = .center
        timeLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        contentView.addSubview(timeLabel)

        // 状态标签
        statusLabel = NSTextField(frame: NSRect(x: 0, y: 6, width: windowWidth, height: 16))
        statusLabel.stringValue = "👁 工作中"
        statusLabel.isEditable = false
        statusLabel.isBordered = false
        statusLabel.backgroundColor = .clear
        statusLabel.textColor = NSColor.systemGreen
        statusLabel.alignment = .center
        statusLabel.font = NSFont.systemFont(ofSize: 10)
        contentView.addSubview(statusLabel)

        floatingWindow.contentView = contentView
        floatingWindow.orderFront(nil)

        // 右键菜单
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "暂停/继续", action: #selector(togglePause), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "立即休息", action: #selector(startBreakNow), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "重置", action: #selector(resetTimer), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "退出", action: #selector(quitApp), keyEquivalent: ""))
        contentView.menu = menu
    }

    func requestNotificationPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    // MARK: - Timer
    func startTimer() {
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
    }

    func tick() {
        guard !isPaused else { return }

        // 工作时：只有用户在才计时
        // 休息时：只有用户不在（没看屏幕）才计时
        if isOnBreak {
            if !isUserPresent {
                remainingSeconds -= 1
            }
        } else {
            // 工作中：用户必须在场才计时
            if isUserPresent {
                remainingSeconds -= 1
            }
        }

        updateDisplay()

        // 只有在用户在场且时间到了才触发休息
        if remainingSeconds <= 0 {
            if isOnBreak {
                endBreak()
            } else if isUserPresent {
                // 确保用户在场时才开始休息
                startBreak()
            }
        }
    }

    func updateDisplay() {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        timeLabel.stringValue = String(format: "%02d:%02d", minutes, seconds)

        if isOnBreak {
            eyeLabel.stringValue = "😌"
        } else {
            let progress = Double(workDuration - remainingSeconds) / Double(workDuration)
            let index = min(Int(progress * Double(eyeEmojis.count)), eyeEmojis.count - 1)
            eyeLabel.stringValue = eyeEmojis[index]
        }
    }

    // MARK: - Break
    func startBreak() {
        isOnBreak = true
        remainingSeconds = breakDuration

        let tip = breakTips.randomElement() ?? "休息一下"
        showNotification(title: "休息时间到！", body: tip + "\n\n请移开视线，倒计时才会开始")

        if soundEnabled {
            NSSound(named: "Glass")?.play()
        }

        statusLabel.stringValue = "👀 请移开视线"
        statusLabel.textColor = NSColor.orange

        // 锁定屏幕
        lockScreen()
    }

    func endBreak() {
        isOnBreak = false
        remainingSeconds = workDuration
        statusLabel.stringValue = "👁 工作中"
        statusLabel.textColor = NSColor.systemGreen

        // 唤醒屏幕
        wakeScreen()

        if soundEnabled {
            NSSound(named: "Pop")?.play()
        }

        showNotification(title: "休息结束", body: "继续工作吧！😃")
    }

    func lockScreen() {
        let task = Process()
        task.launchPath = "/usr/bin/pmset"
        task.arguments = ["displaysleepnow"]
        try? task.run()
    }

    func wakeScreen() {
        let task = Process()
        task.launchPath = "/usr/bin/caffeinate"
        task.arguments = ["-u", "-t", "1"]
        try? task.run()
    }

    func showNotification(title: String, body: String) {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        if soundEnabled {
            content.sound = .default
        }

        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Actions
    @objc func togglePause() {
        isPaused.toggle()
        if isPaused {
            eyeLabel.stringValue = "⏸️"
            statusLabel.stringValue = "已暂停"
            statusLabel.textColor = .gray
        } else {
            statusLabel.stringValue = "👁 工作中"
            statusLabel.textColor = NSColor.systemGreen
            updateDisplay()
        }
    }

    @objc func startBreakNow() {
        remainingSeconds = 0
        isOnBreak = false
        startBreak()
    }

    @objc func resetTimer() {
        isOnBreak = false
        remainingSeconds = workDuration
        isPaused = false
        statusLabel.stringValue = "👁 工作中"
        statusLabel.textColor = NSColor.systemGreen
        updateDisplay()
    }

    @objc func quitApp() {
        captureSession?.stopRunning()
        NSApplication.shared.terminate(nil)
    }
}

// MARK: - Camera Delegate
extension AppDelegate: AVCaptureVideoDataOutputSampleBufferDelegate {
    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let pixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }

        let requestHandler = VNImageRequestHandler(cvPixelBuffer: pixelBuffer, options: [:])
        try? requestHandler.perform([faceDetectionRequest!])
    }
}
