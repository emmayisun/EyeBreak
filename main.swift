import Cocoa

// 创建应用
let app = NSApplication.shared
app.setActivationPolicy(.accessory)  // 不在 Dock 显示

let delegate = AppDelegate()
app.delegate = delegate

// 运行主循环
app.run()
