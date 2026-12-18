# 极简AI (JiJian AI)

一款极简的 AI 聊天 App，iOS 与 Android 双端同版本同步发布。只需填入自己的 API Key（sk）、接口地址和模型名即可使用，不绑定任何一家服务商。

A minimalist AI chat app for iOS and Android, released in lockstep at the same version on both platforms. Bring your own API key, endpoint, and model — no vendor lock-in.

## 功能

- **自带 Key**：支持任意 OpenAI 兼容接口，多服务商、多 Key 自动轮换，配置可导入导出
- **聊天里加服务商**：对 AI 说一句地址和 Key，它直接帮你填进设置并切换
- **工具能力**：AI 可抓取链接内容、生成 Excel/Word/CSV 等真文件、生成图片
- **SSH**：在设置里管理服务器，AI 可直接在你的服务器上执行命令
- **本地 Linux**：App 内置 Alpine Linux 环境（iOS 用 iSH，Android 用 PRoot），AI 可在手机上跑 shell 命令
- **助手预设与长期记忆**：内置多套助手人设，可自定义；说「记住：…」即存入长期记忆
- **语音**：朗读回复、语音输入
- **双端一致**：iOS 与 Android 功能、界面、设置、版本号完全一致，每次更新双端同时发布

## 下载

到 [Releases](https://github.com/jiajiaxiang2691/jijian-ai/releases) 下载最新版：

- iOS：`JiJianAI.ipa`（需自签安装，免费签名 7 天有效）
- Android：`JiJianAI.apk`（直接安装）

## 使用

1. 打开 App，进入设置 → 模型
2. 添加服务商：填接口地址（如 `https://api.example.com/v1`）、API Key、模型名
3. 回到聊天页开始对话

也可以直接在聊天里告诉 AI 服务商地址和 Key，让它帮你添加。

## 构建

双端均由 GitHub Actions 自动编译：

- iOS：SwiftUI，`App.swift` + `project.yml`（XcodeGen），构建工作流 `build.yml`
- Android：Kotlin，`MainActivity.kt`，构建工作流 `build-apk.yml`

## 许可

GPLv3，见 [LICENSE](LICENSE)。第三方组件见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)。
