import Cocoa
import UserNotifications

class AppDelegate: NSObject, NSApplicationDelegate {

    // MARK: - Properties
    var floatingWindow: NSWindow!
    var eyeLabel: NSTextField!
    var timeLabel: NSTextField!
    var timer: Timer?

    // 设置
    let workDuration: Int = 20 * 60  // 20分钟（秒）
    let breakDuration: Int = 20      // 20秒
    var remainingSeconds: Int = 20 * 60
    var isOnBreak = false
    var isPaused = false
    var soundEnabled = true

    // 眼睛表情：从精神到疲惫
    let eyeEmojis = ["😃", "🙂", "😐", "😔", "😩", "😫", "🥱", "😵"]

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
        startTimer()
        requestNotificationPermission()
    }

    // MARK: - Setup
    func setupFloatingWindow() {
        // 窗口大小
        let windowWidth: CGFloat = 70
        let windowHeight: CGFloat = 85

        // 获取屏幕尺寸，放在右上角
        guard let screen = NSScreen.main else { return }
        let screenFrame = screen.visibleFrame
        let windowX = screenFrame.maxX - windowWidth - 10
        let windowY = screenFrame.maxY - windowHeight - 10

        let windowRect = NSRect(x: windowX, y: windowY, width: windowWidth, height: windowHeight)

        // 创建无边框悬浮窗口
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

        // 创建内容视图
        let contentView = NSView(frame: NSRect(x: 0, y: 0, width: windowWidth, height: windowHeight))
        contentView.wantsLayer = true
        contentView.layer?.backgroundColor = NSColor(white: 0.1, alpha: 0.85).cgColor
        contentView.layer?.cornerRadius = 12

        // 眼睛表情
        eyeLabel = NSTextField(frame: NSRect(x: 0, y: 25, width: windowWidth, height: 45))
        eyeLabel.stringValue = "😃"
        eyeLabel.isEditable = false
        eyeLabel.isBordered = false
        eyeLabel.backgroundColor = .clear
        eyeLabel.alignment = .center
        eyeLabel.font = NSFont.systemFont(ofSize: 38)
        contentView.addSubview(eyeLabel)

        // 时间标签
        timeLabel = NSTextField(frame: NSRect(x: 0, y: 8, width: windowWidth, height: 20))
        timeLabel.stringValue = "20:00"
        timeLabel.isEditable = false
        timeLabel.isBordered = false
        timeLabel.backgroundColor = .clear
        timeLabel.textColor = .white
        timeLabel.alignment = .center
        timeLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 14, weight: .medium)
        contentView.addSubview(timeLabel)

        floatingWindow.contentView = contentView
        floatingWindow.orderFront(nil)

        // 添加右键菜单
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

        remainingSeconds -= 1
        updateDisplay()

        if remainingSeconds <= 0 {
            if isOnBreak {
                endBreak()
            } else {
                startBreak()
            }
        }
    }

    func updateDisplay() {
        let minutes = remainingSeconds / 60
        let seconds = remainingSeconds % 60
        timeLabel.stringValue = String(format: "%02d:%02d", minutes, seconds)

        if isOnBreak {
            // 休息时显示闭眼休息的表情
            eyeLabel.stringValue = "😌"
        } else {
            // 工作时：根据进度显示越来越累的表情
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
        showNotification(title: "休息时间到！", body: tip)

        if soundEnabled {
            NSSound(named: "Glass")?.play()
        }

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            self?.lockScreen()
        }
    }

    func endBreak() {
        isOnBreak = false
        remainingSeconds = workDuration

        wakeScreen()

        if soundEnabled {
            NSSound(named: "Pop")?.play()
        }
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
            timeLabel.textColor = .gray
        } else {
            timeLabel.textColor = .white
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
        timeLabel.textColor = .white
        updateDisplay()
    }

    @objc func quitApp() {
        NSApplication.shared.terminate(nil)
    }
}
