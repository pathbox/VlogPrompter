# Vlog 提词器（VlogPrompter）

iPhone 上的轻量提词器 App，支持手动输入、TXT/DOCX 文件导入、相册图片识别、相机拍照识别、文档扫描仪多页扫描，全部用 SwiftUI + Apple Vision 原生实现。

## 功能

- 多脚本管理，本地持久化
- 文本编辑：手动输入 / 粘贴
- 文件导入：`.txt`、`.md`、`.rtf`、`.docx`（旧版 `.doc` 请用 Word 另存为 `.docx`）
- 图片 OCR：相册选图 → Apple Vision 识别中英文
- 拍照 OCR：相机拍一张 → Vision 识别
- 扫描 OCR：VisionKit 文档扫描仪，支持多页连拍 → 全部识别拼接
- 提词器播放：
  - 速度滑块 10–160 px/s
  - 字号滑块 16–64 pt
  - 镜像翻转（外接镜面提词架时使用）
  - 暗色 / 亮色一键切换
  - 中央阅读基准线
  - 暂停 / 继续 / 重置 / 快进到底
  - 录制时屏幕常亮

## 系统要求

- Xcode 15 及以上
- iOS 17 及以上（已设 deployment target 17.0；iPhone 16 自带 iOS 18）
- 代码无任何第三方依赖，纯系统框架（SwiftUI / Vision / VisionKit / PhotosUI / UniformTypeIdentifiers）

## 装到 iPhone 16 的步骤

1. 用数据线把 iPhone 16 连到 Mac，**iPhone 上要点"信任此电脑"**。
2. 双击 `VlogPrompter.xcodeproj` 用 Xcode 打开。
3. 顶部菜单选中 **VlogPrompter target → Signing & Capabilities**：
   - Team：选你自己的 Apple ID（没有就在 Xcode → Settings → Accounts 里加一个免费 Apple ID）
   - Bundle Identifier：默认 `com.carey.vlogprompter`，如和别人冲突就随便改一个唯一值（比如 `com.<你的名字>.vlogprompter`）
4. 顶部设备选择器里选你那台 iPhone 16（不是 simulator）。
5. 按 ⌘R 跑起来。第一次安装会提示在 iPhone 上"信任开发者证书"：
   - iPhone：设置 → 通用 → VPN与设备管理 → 选中你的 Apple ID → 信任
6. 重新打开 App 即可使用。

> 免费 Apple ID 签的 App 证书 7 天有效，到期后用数据线再 Run 一次就续期。够个人自用了。

## 权限说明

App 启动时会按需弹出权限请求。Info.plist 已经填好用途说明：

- `NSCameraUsageDescription`：拍照 OCR / 文档扫描需要
- `NSPhotoLibraryUsageDescription`：相册导入图片 OCR 需要

## 项目结构

```
VlogPrompter/
├── VlogPrompter.xcodeproj/
└── VlogPrompter/
    ├── VlogPrompterApp.swift        // App 入口
    ├── Info.plist                   // 权限说明 + 屏幕方向
    ├── Models/
    │   ├── Script.swift             // 脚本数据模型
    │   └── ScriptStore.swift        // 本地存储（JSON 文件）
    ├── Views/
    │   ├── ContentView.swift        // 脚本列表
    │   ├── ScriptEditorView.swift   // 编辑 + 导入工具栏
    │   └── TeleprompterView.swift   // 全屏提词播放
    ├── Services/
    │   ├── DocumentImporter.swift   // 文本/RTF/DOCX 解析
    │   ├── OCRService.swift         // Vision 文字识别
    │   ├── DocumentScannerView.swift// VisionKit 文档扫描
    │   └── CameraPicker.swift       // 相机拍照
    ├── Assets.xcassets/             // 图标 / 强调色
    └── Preview Content/
```

## 后续可选增强

- 加一个 AVCaptureSession 做"画面+提词"双层显示
- 接入语音识别（SFSpeechRecognizer）做"读到哪滚到哪"
- 提词稿打开 iCloud 同步
- App 图标补全（目前是占位空 set，会显示默认图标，不影响安装）
