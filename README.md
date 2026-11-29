# 随心

随时用文字或语音记下灵感，之后可以浏览、搜索和续写。首版面向 iPhone，最低支持 iOS 26.0。

## 在 Xcode 中运行

打开 [SuiXin.xcodeproj](SuiXin/SuiXin.xcodeproj)，选择 `SuiXin` 方案和一台 iPhone 模拟器。真机运行时，在 Xcode 的 **Signing & Capabilities** 中为应用目标选择自己的开发团队。

## 目录

| 路径 | 内容 |
| --- | --- |
| [`SuiXin/SuiXin/App`](SuiXin/SuiXin/App) | 应用入口与 SwiftData 存储初始化 |
| [`SuiXin/SuiXin/Models`](SuiXin/SuiXin/Models) | 灵感记录模型与保存逻辑 |
| [`SuiXin/SuiXin/Views`](SuiXin/SuiXin/Views) | 首页、录入和续写界面 |
| [`SuiXin/SuiXin/Speech`](SuiXin/SuiXin/Speech) | 麦克风采集与本机语音转写 |
| [`SuiXin/SuiXin/Assets.xcassets`](SuiXin/SuiXin/Assets.xcassets) | 应用图标等资源 |
| [`SuiXin/SuiXinUITests`](SuiXin/SuiXinUITests) | 界面回归测试 |
| [`docs`](docs) | 需求文档、技术方案与版本总结 |

首版归档见 [随心 V1 版本](https://github.com/Ted1412/suixin-ios/releases/tag/suixin-v1)。
