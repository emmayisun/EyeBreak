# EyeBreak 👁️ 护眼休息提醒

一个简单的 macOS 小工具，每 20 分钟提醒你休息 20 秒，保护眼睛。

## 功能

- 🎯 屏幕右上角悬浮窗口显示倒计时
- 😃→😵 表情从精神变疲惫，直观提醒
- 🔒 时间到自动锁屏，强制休息
- 💡 随机显示休息提示（眺望远方、喝水、伸展等）

## 截图

启动后在屏幕右上角显示：

```
┌──────┐
│  😃  │  ← 表情会随时间变化
│ 19:30│  ← 倒计时
└──────┘
```

## 下载使用

1. 下载 [EyeBreak.zip](./EyeBreak.zip)
2. 解压后双击 `EyeBreak.app` 运行
3. 如果提示"无法打开"，去 **系统设置 → 隐私与安全性** 点击「仍要打开」

## 操作方式

- **拖动** 窗口可以移动位置
- **右键点击** 窗口显示菜单：
  - 暂停/继续
  - 立即休息
  - 重置计时
  - 退出

## 自己编译

需要安装 Xcode，然后运行：

```bash
swiftc -o EyeBreak main.swift AppDelegate.swift -framework Cocoa -framework UserNotifications
mkdir -p EyeBreak.app/Contents/MacOS
mv EyeBreak EyeBreak.app/Contents/MacOS/
cp Info.plist EyeBreak.app/Contents/
```

## License

MIT
