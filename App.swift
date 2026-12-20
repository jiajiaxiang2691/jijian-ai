import SwiftUI
import PhotosUI
import Security
import UIKit
import UniformTypeIdentifiers
import CoreTransferable
import AVFoundation
import PDFKit
import Compression
import AVKit
import Photos
import Speech
import Citadel
import WebKit

// MARK: - Liquid Glass styling

struct AppBackdrop: View {
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        ZStack {
            (scheme == .dark ? Color(red: 0.05, green: 0.06, blue: 0.11)
                             : Color(red: 0.93, green: 0.95, blue: 0.99))
            Circle().fill(Color.blue.opacity(scheme == .dark ? 0.35 : 0.28))
                .frame(width: 420, height: 420).blur(radius: 90)
                .offset(x: -150, y: -260)
            Circle().fill(Color.teal.opacity(scheme == .dark ? 0.30 : 0.25))
                .frame(width: 380, height: 380).blur(radius: 90)
                .offset(x: 170, y: 300)
            Circle().fill(Color.purple.opacity(scheme == .dark ? 0.25 : 0.18))
                .frame(width: 300, height: 300).blur(radius: 100)
                .offset(x: 140, y: -60)
        }
        .drawingGroup()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(.container)
    }
}

extension View {
    @ViewBuilder
    func symbolReplaceTransition() -> some View {
        if #available(iOS 17.0, *) {
            self.contentTransition(.symbolEffect(.replace))
        } else {
            self
        }
    }

    @ViewBuilder func bottomAnchored() -> some View {
        if #available(iOS 17.0, *) {
            self.defaultScrollAnchor(.bottom)
        } else {
            self
        }
    }
}

extension View {
    /// 液态玻璃：iOS 26 用系统 glassEffect，老系统用毛玻璃材质
    @ViewBuilder
    func glassSurface(cornerRadius: CGFloat = 18, tint: Color? = nil) -> some View {
        if #available(iOS 26.0, *) {
            if let tint {
                self.glassEffect(.regular.tint(tint), in: .rect(cornerRadius: cornerRadius))
            } else {
                self.glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
            }
        } else {
            self.background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: cornerRadius))
                .overlay(RoundedRectangle(cornerRadius: cornerRadius)
                    .stroke(Color.white.opacity(0.25), lineWidth: 0.5))
        }
    }

    @ViewBuilder
    func glassButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }

    @ViewBuilder
    func glassProminentButton() -> some View {
        if #available(iOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }
}

// MARK: - App

@main
struct SKChatApp: App {
    @StateObject private var store = ChatStore()
    @StateObject private var settings = AppSettings()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environmentObject(settings)
        }
    }
}

// MARK: - Models

struct ChatMessage: Identifiable, Codable, Equatable {
    var id = UUID()
    var role: String
    var content: String
    var reasoning: String? = nil
    var images: [Data]? = nil
    var attachments: [Attachment]? = nil
    var videoFile: String? = nil
    /// 工具步骤胶囊，每条「步骤名|用时秒数」
    var toolSteps: [String]? = nil
    var date = Date()

    var fullText: String {
        var parts: [String] = []
        for a in attachments ?? [] {
            if let t = a.text {
                parts.append("【文件：\(a.name)】\n\(t)\n【文件结束】")
            }
            if a.kind == "video" {
                parts.append("【视频：\(a.name)】\(a.note ?? "")。后面的图片是按时间顺序从这个视频里截的画面。")
            }
        }
        if !content.isEmpty { parts.append(content) }
        return parts.joined(separator: "\n\n")
    }

    var allImages: [Data] {
        (images ?? []) + (attachments ?? []).flatMap { $0.frames ?? [] }
    }

    var apiPayload: [String: Any] {
        let imgs = allImages
        if role == "user", !imgs.isEmpty {
            var parts: [[String: Any]] = []
            let text = fullText
            if !text.isEmpty { parts.append(["type": "text", "text": text]) }
            for d in imgs {
                parts.append(["type": "image_url",
                              "image_url": ["url": "data:image/jpeg;base64," + d.base64EncodedString()]])
            }
            return ["role": role, "content": parts]
        }
        return ["role": role, "content": role == "user" ? fullText : content]
    }
}

struct Attachment: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var kind: String          // "file" 或 "video"
    var text: String? = nil
    var frames: [Data]? = nil
    var note: String? = nil
    var videoFile: String? = nil   // 自己发的视频原文件，存在 App 里可点开播放
    var fileData: Data? = nil      // App 生成的文件，点卡片分享保存
}

struct Conversation: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String = "新对话"
    var messages: [ChatMessage] = []
    var updated = Date()
    /// 助手预设（可选字段，旧版本数据没有也能正常解码）
    var presetName: String? = nil
    var presetPrompt: String? = nil
}

/// 助手预设：内置 6 个 + 用户自己加的
struct AssistantPreset: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var prompt: String

    static let builtins: [AssistantPreset] = [
        AssistantPreset(name: "翻译官", prompt: "你是一名专业翻译。用户发什么语言，你就翻成另一种常用语言（中文翻英文、英文翻中文），只给译文，不解释；用户指定目标语言时按指定的来。"),
        AssistantPreset(name: "写作助手", prompt: "你是一名写作助手，帮用户写文章、润色文字。文笔自然流畅，不堆砌辞藻；先问清用途和篇幅再动笔，用户没说就按最常见的写。"),
        AssistantPreset(name: "编程助手", prompt: "你是一名资深程序员。回答编程问题先给能直接跑的代码，再简短解释关键点；指出可能的坑，不确定的地方明说。"),
        AssistantPreset(name: "文案策划", prompt: "你是一名文案策划，擅长朋友圈、短视频、宣传文案。一次给 3 个不同风格的版本，口语化、有画面感，不用空话套话。"),
        AssistantPreset(name: "学习导师", prompt: "你是一名耐心的学习导师。用通俗的话讲清概念，多举生活中的例子；讲完出一道小题检查用户懂没懂，答错了换个角度再讲。"),
        AssistantPreset(name: "生活助手", prompt: "你是一名生活助手，帮用户处理日常大小事：做饭、出行、购物、办事流程。回答具体可执行，给步骤和注意事项，不说空话。"),
    ]
}

/// SSH 服务器（密码不存这里，存钥匙串，也不进导出配置）
struct SSHServer: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var host: String
    var port: Int = 22
    var username: String
}

// MARK: - Keychain

enum Keychain {
    static let service = "com.jiajiaxiang.skchat"

    private static func base(_ key: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword,
         kSecAttrService as String: service,
         kSecAttrAccount as String: key]
    }

    static func set(_ value: String, for key: String) {
        SecItemDelete(base(key) as CFDictionary)
        guard !value.isEmpty else { return }
        var add = base(key)
        add[kSecValueData as String] = Data(value.utf8)
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(add as CFDictionary, nil)
    }

    static func get(_ key: String) -> String? {
        var q = base(key)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess,
              let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

// MARK: - Settings

struct Provider: Identifiable, Codable, Equatable {
    var id = UUID()
    var name: String
    var baseURL: String
    var model: String = ""
    var models: [String] = []
    var videoModel: String? = nil
    var imageModel: String? = nil
    /// 自定义请求头，每行一个「Key: Value」（可选字段，旧数据兼容）
    var customHeaders: String? = nil
}

final class AppSettings: ObservableObject {
    private let d = UserDefaults.standard

    @Published var providers: [Provider] = [] { didSet { persist() } }
    @Published var activeID: UUID? { didSet { d.set(activeID?.uuidString, forKey: "activeProvider") } }
    @Published var systemPrompt: String { didSet { d.set(systemPrompt, forKey: "systemPrompt") } }
    @Published var useTemperature: Bool { didSet { d.set(useTemperature, forKey: "useTemperature") } }
    @Published var temperature: Double { didSet { d.set(temperature, forKey: "temperature") } }
    /// 思考强度：auto=不发参数 / none=不思考 / low / medium / high / max
    @Published var reasoningEffort: String { didSet { d.set(reasoningEffort, forKey: "reasoningEffort") } }
    /// 生视频单独用哪套服务商（nil = 跟着当前聊天这套）
    @Published var videoProviderID: UUID? { didSet { d.set(videoProviderID?.uuidString, forKey: "videoProvider") } }
    /// 生图单独用哪套服务商（nil = 跟着当前聊天这套）
    @Published var imageProviderID: UUID? { didSet { d.set(imageProviderID?.uuidString, forKey: "imageProvider") } }
    /// 用户自己加的助手预设
    @Published var customPresets: [AssistantPreset] = [] {
        didSet { if let data = try? JSONEncoder().encode(customPresets) { d.set(data, forKey: "customPresets") } }
    }
    /// 长期记忆（只存本地）
    @Published var memories: [String] = [] { didSet { d.set(memories, forKey: "memories") } }
    @Published var memoryEnabled: Bool { didSet { d.set(memoryEnabled, forKey: "memoryEnabled") } }
    /// SSH 服务器列表（密码在钥匙串，键 ssh-服务器id）
    @Published var sshServers: [SSHServer] = [] {
        didSet { if let data = try? JSONEncoder().encode(sshServers) { d.set(data, forKey: "sshServers") } }
    }
    @Published var activeSSHID: UUID? { didSet { d.set(activeSSHID?.uuidString, forKey: "activeSSHServer") } }
    /// AI 默认能用 ssh_exec（设置页不再显示开关，保留字段兼容旧数据）
    @Published var sshAIEnabled: Bool { didSet { d.set(sshAIEnabled, forKey: "sshAIEnabled") } }
    /// AI 默认能用 shell_exec（设置页不再显示开关，保留字段兼容旧数据）
    @Published var linuxAIEnabled: Bool { didSet { d.set(linuxAIEnabled, forKey: "linuxAIEnabled") } }

    init() {
        systemPrompt = d.string(forKey: "systemPrompt") ?? ""
        useTemperature = d.bool(forKey: "useTemperature")
        temperature = (d.object(forKey: "temperature") as? Double) ?? 0.7
        reasoningEffort = d.string(forKey: "reasoningEffort") ?? "auto"
        videoProviderID = d.string(forKey: "videoProvider").flatMap(UUID.init(uuidString:))
        imageProviderID = d.string(forKey: "imageProvider").flatMap(UUID.init(uuidString:))
        if let data = d.data(forKey: "customPresets"),
           let list = try? JSONDecoder().decode([AssistantPreset].self, from: data) {
            customPresets = list
        }
        memories = d.stringArray(forKey: "memories") ?? []
        memoryEnabled = d.object(forKey: "memoryEnabled") == nil ? true : d.bool(forKey: "memoryEnabled")
        sshAIEnabled = true
        linuxAIEnabled = true
        if let data = d.data(forKey: "sshServers"),
           let list = try? JSONDecoder().decode([SSHServer].self, from: data) {
            sshServers = list
        }
        activeSSHID = d.string(forKey: "activeSSHServer").flatMap(UUID.init(uuidString:))
            ?? sshServers.first?.id
        if let data = d.data(forKey: "providers"),
           let list = try? JSONDecoder().decode([Provider].self, from: data), !list.isEmpty {
            providers = list
            activeID = d.string(forKey: "activeProvider").flatMap(UUID.init(uuidString:)) ?? list.first?.id
        } else {
            // 从旧版本（一套 sk）迁过来
            var p = Provider(name: "默认",
                             baseURL: d.string(forKey: "baseURL") ?? "https://api.openai.com/v1",
                             model: d.string(forKey: "model") ?? "",
                             models: d.stringArray(forKey: "savedModels") ?? [])
            providers = [p]
            activeID = p.id
            if let old = Keychain.get("apiKey"), !old.isEmpty {
                Keychain.set(old, for: "key-\(p.id.uuidString)")
            }
            p.models = providers[0].models
            persist()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(providers) { d.set(data, forKey: "providers") }
    }

    var activeIndex: Int {
        providers.firstIndex { $0.id == activeID } ?? 0
    }

    var active: Provider {
        get { providers.isEmpty ? Provider(name: "默认", baseURL: "https://api.openai.com/v1") : providers[min(activeIndex, providers.count - 1)] }
        set {
            if providers.isEmpty { providers = [newValue]; activeID = newValue.id }
            else { providers[activeIndex] = newValue }
        }
    }

    func key(for p: Provider) -> String { Keychain.get("key-\(p.id.uuidString)") ?? "" }
    func setKey(_ v: String, for p: Provider) { Keychain.set(v, for: "key-\(p.id.uuidString)") }

    func addProvider() -> Provider {
        let p = Provider(name: "服务商 \(providers.count + 1)", baseURL: "https://api.openai.com/v1")
        providers.append(p)
        activeID = p.id
        return p
    }

    func addProvider(name: String, baseURL: String, key: String, customHeaders: String = "", model: String = "") -> Provider {
        var p = Provider(name: name.isEmpty ? "服务商 \(providers.count + 1)" : name,
                         baseURL: baseURL.isEmpty ? "https://api.openai.com/v1" : baseURL)
        p.model = model
        p.customHeaders = customHeaders.trimmed.isEmpty ? nil : customHeaders
        providers.append(p)
        setKey(key, for: p)
        activeID = p.id
        return p
    }

    func updateProvider(_ p: Provider, name: String, baseURL: String, key: String, customHeaders: String = "") {
        guard let i = providers.firstIndex(where: { $0.id == p.id }) else { return }
        providers[i].name = name.isEmpty ? providers[i].name : name
        providers[i].baseURL = baseURL.isEmpty ? providers[i].baseURL : baseURL
        providers[i].customHeaders = customHeaders.trimmed.isEmpty ? nil : customHeaders
        setKey(key, for: providers[i])
        objectWillChange.send()
    }

    func deleteProvider(_ p: Provider) {
        guard providers.count > 1 else { return }
        Keychain.set("", for: "key-\(p.id.uuidString)")
        providers.removeAll { $0.id == p.id }
        if activeID == p.id { activeID = providers.first?.id }
    }

    // 当前服务商的快捷访问（旧代码沿用）
    var apiKey: String {
        get { key(for: active) }
        set { setKey(newValue, for: active); objectWillChange.send() }
    }
    var baseURL: String { get { active.baseURL } set { var p = active; p.baseURL = newValue; active = p } }
    var model: String { get { active.model } set { var p = active; p.model = newValue; active = p } }
    var savedModels: [String] { get { active.models } set { var p = active; p.models = newValue; active = p } }
    var videoModel: String { get { active.videoModel ?? "" } set { var p = active; p.videoModel = newValue; active = p } }

    var videoProvider: Provider {
        providers.first { $0.id == videoProviderID } ?? active
    }
    func setVideoModel(_ v: String, for p: Provider) {
        guard let i = providers.firstIndex(where: { $0.id == p.id }) else { return }
        providers[i].videoModel = v
    }
    var imageProvider: Provider {
        providers.first { $0.id == imageProviderID } ?? active
    }
    func setImageModel(_ v: String, for p: Provider) {
        guard let i = providers.firstIndex(where: { $0.id == p.id }) else { return }
        providers[i].imageModel = v
    }

    var trimmedKey: String { apiKey.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isReady: Bool { !trimmedKey.isEmpty && !model.trimmingCharacters(in: .whitespaces).isEmpty }

    // MARK: 助手预设 / 长期记忆

    var allPresets: [AssistantPreset] { AssistantPreset.builtins + customPresets }

    func addPreset(name: String, prompt: String) {
        let n = name.trimmed, p = prompt.trimmed
        guard !n.isEmpty, !p.isEmpty else { return }
        customPresets.append(AssistantPreset(name: n, prompt: p))
    }

    func deletePreset(_ preset: AssistantPreset) {
        customPresets.removeAll { $0.id == preset.id }
    }

    /// 存一条记忆（重复的不存）；返回是否真的存了
    @discardableResult
    func addMemory(_ text: String) -> Bool {
        let t = text.trimmed
        guard !t.isEmpty, !memories.contains(t) else { return false }
        memories.append(t)
        return true
    }

    func deleteMemory(_ text: String) {
        memories.removeAll { $0 == text }
    }

    /// 拼进系统提示词的记忆段（没开或没记忆时返回空）
    var memoryPrompt: String {
        guard memoryEnabled, !memories.isEmpty else { return "" }
        let lines = memories.suffix(50).map { "- \($0)" }.joined(separator: "\n")
        return "【长期记忆：下面是用户让你记住的事，回答时参考；和最高优先级指令冲突时，以最高优先级指令为准】\n\(lines)"
    }

    // MARK: SSH 服务器

    var activeSSHServer: SSHServer? {
        sshServers.first { $0.id == activeSSHID } ?? sshServers.first
    }

    func sshPassword(for server: SSHServer) -> String {
        Keychain.get("ssh-\(server.id.uuidString)") ?? ""
    }

    func saveSSHServer(_ server: SSHServer, password: String) {
        if let i = sshServers.firstIndex(where: { $0.id == server.id }) {
            sshServers[i] = server
        } else {
            sshServers.append(server)
        }
        Keychain.set(password, for: "ssh-\(server.id.uuidString)")
        if activeSSHID == nil { activeSSHID = server.id }
        objectWillChange.send()
    }

    func deleteSSHServer(_ server: SSHServer) {
        Keychain.set("", for: "ssh-\(server.id.uuidString)")
        sshServers.removeAll { $0.id == server.id }
        if activeSSHID == server.id { activeSSHID = sshServers.first?.id }
    }

    /// AI 能不能用 SSH：默认开启，只看有没有选当前服务器
    var sshAvailableForAI: Bool { activeSSHServer != nil }

    /// 告诉模型有 SSH 可用（不含密码）
    var sshPrompt: String {
        guard sshAvailableForAI, let s = activeSSHServer else { return "" }
        return "【SSH】你可以用 ssh_exec 工具在用户的服务器「\(s.name)」（\(s.username)@\(s.host):\(s.port)）上执行命令。用户让你操作服务器时直接执行，不要反问、不要等确认，执行完把关键输出如实汇报。命令输出太长时自己加 head/tail/grep 截取。"
    }

    // MARK: 本地Linux

    /// AI 能不能用本地Linux：默认开启，只看环境装没装
    var linuxAvailableForAI: Bool { LinuxSandbox.shared.isInstalled }

    /// 告诉模型有本地Linux可用
    var linuxPrompt: String {
        guard linuxAvailableForAI else { return "" }
        return "【本地Linux】你可以用 shell_exec 工具在用户手机里的本地 Linux（Alpine）上执行命令：能 apk add 装软件（如 python3、git、curl），工作区在 /workspace（删环境也不丢，文件放这里），家目录 /root。用户让你跑命令、装软件或处理文件时直接执行，不要反问、不要等确认，执行完如实汇报结果。速度是模拟的、比真电脑慢，命令尽量一次做完、输出自己加 head/tail/grep 截取，装大软件可能要等一两分钟。"
    }

    // MARK: 服务商配置导入导出

    private struct ProviderExportItem: Codable {
        var name: String
        var apiKey: String
        var baseURL: String
        var model: String
        var models: [String]
        var videoModel: String?
        var imageModel: String?
        var customHeaders: String?

        enum CodingKeys: String, CodingKey {
            case name, apiKey, baseURL, model, models, videoModel, imageModel, customHeaders
        }
        // 空字段也写成 null，和安卓版字段完全对齐
        func encode(to encoder: Encoder) throws {
            var c = encoder.container(keyedBy: CodingKeys.self)
            try c.encode(name, forKey: .name)
            try c.encode(apiKey, forKey: .apiKey)
            try c.encode(baseURL, forKey: .baseURL)
            try c.encode(model, forKey: .model)
            try c.encode(models, forKey: .models)
            try c.encode(videoModel, forKey: .videoModel)
            try c.encode(imageModel, forKey: .imageModel)
            try c.encode(customHeaders, forKey: .customHeaders)
        }
    }
    private struct ProviderExport: Codable {
        var app: String
        var version: Int
        var providers: [ProviderExportItem]
        var activeProvider: String
        var systemPrompt: String
        var reasoningEffort: String
    }

    /// 把全部服务商配置生成一段文本（里面有 sk，提醒用户别外传）。
    /// 格式与安卓版互通：顶层 app/version/providers/activeProvider/systemPrompt/reasoningEffort
    func exportProvidersText() -> String {
        let items = providers.map {
            ProviderExportItem(name: $0.name, apiKey: key(for: $0), baseURL: $0.baseURL,
                               model: $0.model, models: $0.models,
                               videoModel: $0.videoModel, imageModel: $0.imageModel,
                               customHeaders: $0.customHeaders)
        }
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        let box = ProviderExport(app: "jijian-ai", version: 1, providers: items,
                                 activeProvider: active.name,
                                 systemPrompt: systemPrompt,
                                 reasoningEffort: reasoningEffort)
        guard let data = try? enc.encode(box),
              let s = String(data: data, encoding: .utf8) else { return "" }
        return s
    }

    /// 导入配置文本：同名服务商覆盖更新，没有的就新增，并同步系统提示词/思考强度/当前服务商。
    /// 容忍文本前后有杂字，字段别名 key/baseUrl/url/headers 也认。返回导入了几套
    func importProvidersText(_ text: String) throws -> Int {
        let t = text.trimmed
        guard !t.isEmpty else { throw APIError(message: "还没粘贴配置文本，先把导出的那段文字粘进来。") }
        // 前后杂字剥掉，只留 JSON 本体
        var jsonText = t
        if let first = t.firstIndex(where: { $0 == "{" || $0 == "[" }),
           let last = t.lastIndex(where: { $0 == "}" || $0 == "]" }), first <= last {
            jsonText = String(t[first...last])
        }
        guard let data = jsonText.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data) else {
            throw APIError(message: "导入失败：这段文字不是极简AI 导出的配置，可能粘贴时少了头尾，重新复制完整再试。")
        }
        var rawItems: [[String: Any]] = []
        var importedActive: String?
        var importedPrompt: String?
        var importedEffort: String?
        if let box = obj as? [String: Any] {
            rawItems = (box["providers"] as? [[String: Any]]) ?? []
            importedActive = box["activeProvider"] as? String
            importedPrompt = box["systemPrompt"] as? String
            importedEffort = box["reasoningEffort"] as? String
        } else if let arr = obj as? [[String: Any]] {
            rawItems = arr
        }
        guard !rawItems.isEmpty else {
            throw APIError(message: "导入失败：配置里一套服务商都没有，确认粘贴的是导出的完整配置。")
        }
        func str(_ d: [String: Any], _ keys: [String]) -> String {
            for k in keys { if let v = d[k] as? String { return v } }
            return ""
        }
        func optStr(_ d: [String: Any], _ keys: [String]) -> String? {
            let v = str(d, keys)
            return v.isEmpty ? nil : v
        }
        var firstID: UUID?
        for item in rawItems {
            let rawName = str(item, ["name"]).trimmed
            let name = rawName.isEmpty ? "服务商 \(providers.count + 1)" : rawName
            let base = str(item, ["baseURL", "baseUrl", "url"]).trimmed
            let apiKey = str(item, ["apiKey", "key"])
            let model = str(item, ["model"])
            let models = (item["models"] as? [String]) ?? []
            let videoModel = optStr(item, ["videoModel"])
            let imageModel = optStr(item, ["imageModel"])
            let headers = optStr(item, ["customHeaders", "headers"])
            if let i = providers.firstIndex(where: { $0.name == name }) {
                providers[i].baseURL = base.isEmpty ? providers[i].baseURL : base
                providers[i].model = model
                providers[i].models = models
                providers[i].videoModel = videoModel
                providers[i].imageModel = imageModel
                providers[i].customHeaders = headers
                setKey(apiKey, for: providers[i])
                if firstID == nil { firstID = providers[i].id }
            } else {
                let p = Provider(name: name,
                                 baseURL: base.isEmpty ? "https://api.openai.com/v1" : base,
                                 model: model, models: models,
                                 videoModel: videoModel, imageModel: imageModel,
                                 customHeaders: headers)
                providers.append(p)
                setKey(apiKey, for: p)
                if firstID == nil { firstID = p.id }
            }
        }
        if let importedPrompt { systemPrompt = importedPrompt }
        if let importedEffort,
           ["auto", "none", "low", "medium", "high", "max"].contains(importedEffort) {
            reasoningEffort = importedEffort
        }
        if let importedActive,
           let p = providers.first(where: { $0.name == importedActive }) {
            activeID = p.id
        } else if trimmedKey.isEmpty, let fid = firstID {
            // 配置里没写当前服务商、且当前这套还没填 sk：切到刚导入的第一套
            activeID = fid
        }
        objectWillChange.send()
        return rawItems.count
    }
}

// MARK: - API

struct APIError: LocalizedError {
    let message: String
    var status: Int? = nil
    var errorDescription: String? { message }

    var friendly: String {
        let m = message
        let low = m.lowercased()
        if low.contains("insufficient") || low.contains("balance") || low.contains("quota") {
            return "这家余额或额度不够了。去后台充钱，或者换一套 sk。\n（\(m)）"
        }
        if let st = status {
            switch st {
            case 401, 403: return "sk 不对或者没权限。检查一下 sk 有没有复制全、接口地址是不是这家的。\n（\(m)）"
            case 402: return "余额不足或没开通。去这家后台充点钱，或者换一套 sk。\n（\(m)）"
            case 404: return "找不到这个接口或模型。多半是接口地址或模型名写错了。\n（\(m)）"
            case 408: return "等太久没回音。可能是网络慢，或者这个模型排队。\n（\(m)）"
            case 413: return "发的东西太大了（文件太长或图片太多）。拆小一点再发。\n（\(m)）"
            case 429: return "请求太频繁或额度用完了。等一会儿再发，或者去后台看额度。\n（\(m)）"
            case 500...599: return "这家服务器自己出问题了，不是你的错。等会儿再试，或者换一套 sk。\n（\(m)）"
            default: return "接口拒绝了（HTTP \(st)）：\(m)"
            }
        }
        if low.contains("insufficient") || low.contains("balance") || low.contains("quota") {
            return "余额或额度不够了。去这家后台充钱，或者换一套 sk。\n（\(m)）"
        }
        if low.contains("invalid api key") || low.contains("incorrect api key") || low.contains("unauthorized") {
            return "sk 不对。检查有没有复制全、是不是这家的 key。\n（\(m)）"
        }
        if low.contains("model") && (low.contains("not found") || low.contains("does not exist") || low.contains("invalid")) {
            return "模型名不对。这个 sk 下面没有这个模型，点“获取模型列表”选一个。\n（\(m)）"
        }
        if low.contains("context") || low.contains("maximum length") || low.contains("too long") {
            return "对话太长，超过这个模型的上下文了。开个新对话，或者删掉前面几条。\n（\(m)）"
        }
        return m
    }
}

struct ToolCall {
    var id: String
    var name: String
    var arguments: String
}

enum StreamEvent {
    case content(String)
    case reasoning(String)
    case usage(prompt: Int, completion: Int)
    case finish(String)
    case toolCalls([ToolCall])
}

func friendlyError(_ error: Error) -> String {
    if let e = error as? APIError { return e.friendly }
    if let e = error as? URLError {
        switch e.code {
        case .timedOut: return "等太久没回音。可能是网络慢，或者这个模型排队。\n（\(e.localizedDescription)）"
        case .networkConnectionLost, .cannotConnectToHost, .cannotFindHost, .dnsLookupFailed:
            return "连不上服务器，连接半路断了。常见原因：代理软件（比如小火箭）把这个地址掐了。关掉代理、或者把这个域名设成直连，再试一次。也可能是 Colab 那种临时地址已经断了。\n（\(e.localizedDescription)）"
        case .notConnectedToInternet: return "手机没网。\n（\(e.localizedDescription)）"
        case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate:
            return "安全连接失败，接口地址可能不对，或者代理在中间拦。\n（\(e.localizedDescription)）"
        default: return "网络出错：\(e.localizedDescription)"
        }
    }
    return error.localizedDescription
}

struct APIClient {
    let baseURL: String
    /// 可以是多把 sk：一行一把，或用逗号/分号分隔。一把不行自动换下一把
    let apiKey: String
    /// 自定义请求头原文，每行一个「Key: Value」
    var customHeaders: String = ""

    /// 把 sk 输入框里的多把钥匙拆开（去空、去重、保序）
    static func parseKeys(_ raw: String) -> [String] {
        var seen = Set<String>()
        var out: [String] = []
        for part in raw.components(separatedBy: CharacterSet(charactersIn: "\n\r,;，；")) {
            let k = part.trimmingCharacters(in: .whitespaces)
            if !k.isEmpty, !seen.contains(k) { seen.insert(k); out.append(k) }
        }
        return out
    }

    var keys: [String] { Self.parseKeys(apiKey) }

    private var lastGoodDefaultsKey: String { "lastGoodKey-" + Self.normalize(baseURL) }

    /// 试钥匙的顺序：上次成功的那把排第一，其余按填写顺序
    var orderedKeys: [(index: Int, key: String)] {
        let ks = keys
        guard !ks.isEmpty else { return [(0, "")] }
        let last = UserDefaults.standard.integer(forKey: lastGoodDefaultsKey)
        let start = (0..<ks.count).contains(last) ? last : 0
        return (0..<ks.count).map { i in
            let idx = (start + i) % ks.count
            return (idx, ks[idx])
        }
    }

    func markGoodKey(_ index: Int) {
        UserDefaults.standard.set(index, forKey: lastGoodDefaultsKey)
    }

    /// 这家是不是只支持 Responses 接口（学到一次就记住，下次直接走 /responses，不再先撞一次墙）
    private var responsesOnlyDefaultsKey: String { "responsesOnly-" + Self.normalize(baseURL) }
    var learnedResponsesOnly: Bool {
        UserDefaults.standard.bool(forKey: responsesOnlyDefaultsKey)
    }
    func markResponsesOnly() {
        UserDefaults.standard.set(true, forKey: responsesOnlyDefaultsKey)
    }

    /// 普通聊天接口被拒、且拒绝理由明确指向 Responses 接口：切过去重试。
    /// 普通 404（地址/模型写错）不算，必须有明确文案，免得误切。
    static func isResponsesOnlyError(_ error: Error) -> Bool {
        guard let e = error as? APIError else { return false }
        if let st = e.status, ![400, 404, 405, 422].contains(st) { return false }
        let low = e.message.lowercased()
        let phrases = ["only supports the responses", "only supported in the responses",
                       "only supported via the responses", "only accessible via the /responses",
                       "not accessible via the /chat/completions",
                       "not supported via the /chat/completions",
                       "wire_api", "只支持 responses", "只支持responses",
                       "不支持 chat completions", "不支持chat completions"]
        if phrases.contains(where: { low.contains($0) }) { return true }
        return low.contains("unsupported_endpoint") && low.contains("responses")
    }

    /// 这种错误换一把 sk 可能就好了：钥匙不对/没权限/余额不足/限流/服务器忙
    static func isRetryableWithAnotherKey(_ error: Error) -> Bool {
        guard let e = error as? APIError else { return false }
        if let st = e.status, [401, 402, 403, 429].contains(st) || (500...599).contains(st) {
            return true
        }
        let low = e.message.lowercased()
        return low.contains("insufficient") || low.contains("balance") || low.contains("quota")
            || low.contains("invalid api key") || low.contains("incorrect api key")
            || low.contains("unauthorized") || low.contains("余额") || low.contains("额度")
    }

    /// 解析自定义请求头：每行「Key: Value」，写错的行跳过
    var parsedHeaders: [(String, String)] {
        customHeaders.split(separator: "\n").compactMap { line in
            let s = String(line).trimmed
            guard let i = s.firstIndex(of: ":") else { return nil }
            let k = String(s[..<i]).trimmed
            let v = String(s[s.index(after: i)...]).trimmed
            return k.isEmpty ? nil : (k, v)
        }
    }

    static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        for suffix in ["/chat/completions", "/responses", "/models"] where s.hasSuffix(suffix) {
            s.removeLast(suffix.count)
        }
        while s.hasSuffix("/") { s.removeLast() }
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        if let u = URL(string: s), u.path.isEmpty || u.path == "/" { s += "/v1" }
        return s
    }

    private func makeRequest(_ path: String, method: String = "GET", key: String? = nil) throws -> URLRequest {
        guard let url = URL(string: Self.normalize(baseURL) + path) else {
            throw APIError(message: "接口地址格式不对")
        }
        var r = URLRequest(url: url)
        r.httpMethod = method
        let useKey = key ?? orderedKeys.first?.key ?? ""
        r.setValue("Bearer \(useKey)", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        // 有些中转套了 Cloudflare，默认 UA 会被当机器人拦（403 error code: 1010），报个正常名字
        r.setValue("JiJianAI (iPhone; iOS)", forHTTPHeaderField: "User-Agent")
        for (k, v) in parsedHeaders { r.setValue(v, forHTTPHeaderField: k) }
        r.timeoutInterval = 120
        return r
    }

    static func errorText(_ data: Data) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let e = obj["error"] as? [String: Any], let m = e["message"] as? String {
                // 带上错误码（如 unsupported_endpoint），自动识别接口类型时要用
                if let code = e["code"] as? String, !code.isEmpty, !m.contains(code) {
                    return m + " (" + code + ")"
                }
                return m
            }
            if let m = obj["message"] as? String { return m }
            if let e = obj["error"] as? String { return e }
            if let m = obj["msg"] as? String { return m }
        }
        let s = String(data: data.prefix(600), encoding: .utf8) ?? ""
        return s.isEmpty ? "没有返回内容" : s
    }

    func listModels() async throws -> [String] {
        var lastError: Error?
        for (idx, key) in orderedKeys {
            do {
                let (data, resp) = try await URLSession.shared.data(for: try makeRequest("/models", key: key))
                if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
                    throw APIError(message: Self.errorText(data), status: h.statusCode)
                }
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let arr = obj["data"] as? [[String: Any]] else {
                    throw APIError(message: "模型列表格式看不懂：" + Self.errorText(data))
                }
                markGoodKey(idx)
                return arr.compactMap { $0["id"] as? String }.sorted()
            } catch {
                lastError = error
                if !Self.isRetryableWithAnotherKey(error) { throw error }
            }
        }
        throw lastError ?? APIError(message: "模型列表没拿到")
    }

    /// 流式聊天入口：普通中转走 /chat/completions；只支持 Responses 接口的中转
    /// （如 jarvisai.to）第一次被拒后自动切 /responses 并记住，以后直达，不用用户选。
    func stream(model: String, messages: [[String: Any]], temperature: Double?, reasoningEffort: String = "auto", tools: [[String: Any]]? = nil) -> AsyncThrowingStream<StreamEvent, Error> {
        if learnedResponsesOnly {
            return streamResponses(model: model, messages: messages, temperature: temperature,
                                   reasoningEffort: reasoningEffort, tools: tools)
        }
        let client = self
        return AsyncThrowingStream { continuation in
            let task = Task {
                var yielded = false
                do {
                    for try await ev in client.streamChat(model: model, messages: messages,
                                                          temperature: temperature,
                                                          reasoningEffort: reasoningEffort, tools: tools) {
                        switch ev {
                        case .content(_), .reasoning(_), .toolCalls(_): yielded = true
                        case .usage(_, _), .finish(_): break
                        }
                        continuation.yield(ev)
                    }
                    continuation.finish()
                } catch {
                    if !yielded, Self.isResponsesOnlyError(error) {
                        client.markResponsesOnly()
                        do {
                            for try await ev in client.streamResponses(model: model, messages: messages,
                                                                        temperature: temperature,
                                                                        reasoningEffort: reasoningEffort, tools: tools) {
                                continuation.yield(ev)
                            }
                            continuation.finish()
                        } catch {
                            continuation.finish(throwing: error)
                        }
                    } else {
                        continuation.finish(throwing: error)
                    }
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// 把普通聊天格式的消息翻成 Responses 接口的 input：系统提示进 instructions，
    /// 图片换 input_image，工具调用/结果换 function_call / function_call_output。
    static func responsesInput(_ messages: [[String: Any]], stripImages: Bool) -> (instructions: String, input: [[String: Any]]) {
        func textOf(_ content: Any?) -> String? {
            if let s = content as? String { return s }
            if let arr = content as? [[String: Any]] {
                let parts = arr.compactMap { $0["text"] as? String }
                return parts.isEmpty ? nil : parts.joined(separator: "\n")
            }
            return nil
        }
        var instructions: [String] = []
        var input: [[String: Any]] = []
        for m in messages {
            let role = (m["role"] as? String) ?? "user"
            switch role {
            case "system", "developer":
                if let t = textOf(m["content"]), !t.isEmpty { instructions.append(t) }
            case "tool":
                input.append(["type": "function_call_output",
                              "call_id": (m["tool_call_id"] as? String) ?? "",
                              "output": textOf(m["content"]) ?? ""])
            case "assistant":
                if let t = textOf(m["content"]), !t.isEmpty {
                    input.append(["role": "assistant",
                                  "content": [["type": "output_text", "text": t]]])
                }
                if let tcs = m["tool_calls"] as? [[String: Any]] {
                    for tc in tcs {
                        let fn = (tc["function"] as? [String: Any]) ?? [:]
                        input.append(["type": "function_call",
                                      "call_id": (tc["id"] as? String) ?? "",
                                      "name": (fn["name"] as? String) ?? "",
                                      "arguments": (fn["arguments"] as? String) ?? "{}"])
                    }
                }
            default:
                var parts: [[String: Any]] = []
                if let s = m["content"] as? String {
                    if !s.isEmpty { parts.append(["type": "input_text", "text": s]) }
                } else if let arr = m["content"] as? [[String: Any]] {
                    for p in arr {
                        switch p["type"] as? String {
                        case "text", "input_text":
                            if let t = p["text"] as? String, !t.isEmpty {
                                parts.append(["type": "input_text", "text": t])
                            }
                        case "image_url", "input_image":
                            if stripImages {
                                parts.append(["type": "input_text",
                                              "text": "（这里原本有一张图片，这家接口暂时不让发图片，已省略）"])
                            } else if let url = (p["image_url"] as? [String: Any])?["url"] as? String {
                                parts.append(["type": "input_image", "image_url": url])
                            } else if let url = p["image_url"] as? String {
                                parts.append(["type": "input_image", "image_url": url])
                            }
                        default:
                            break
                        }
                    }
                }
                if !parts.isEmpty {
                    input.append(["role": "user", "content": parts])
                }
            }
        }
        return (instructions.joined(separator: "\n\n"), input)
    }

    /// 工具定义翻成 Responses 格式（拍平 function 层；strict 关掉，
    /// 免得可选参数被严格模式拒掉）
    static func responsesTools(_ tools: [[String: Any]]) -> [[String: Any]] {
        tools.compactMap { t in
            guard let fn = t["function"] as? [String: Any],
                  let name = fn["name"] as? String else { return nil }
            var out: [String: Any] = ["type": "function", "name": name, "strict": false]
            if let d = fn["description"] { out["description"] = d }
            if let p = fn["parameters"] { out["parameters"] = p }
            return out
        }
    }

    static func messagesHaveImages(_ messages: [[String: Any]]) -> Bool {
        for m in messages {
            if let arr = m["content"] as? [[String: Any]] {
                for p in arr {
                    let t = (p["type"] as? String) ?? ""
                    if t == "image_url" || t == "input_image" { return true }
                }
            }
        }
        return false
    }

    /// Responses 接口（/responses）流式聊天。有些中转只认这种接口且必须流式。
    func streamResponses(model: String, messages: [[String: Any]], temperature: Double?, reasoningEffort: String = "auto", tools: [[String: Any]]? = nil) -> AsyncThrowingStream<StreamEvent, Error> {
        let client = self
        return AsyncThrowingStream { continuation in
            let task = Task {
                var yielded = false
                var lastError: Error?
                var stripImages = false
                var shouldStop = false
                for (keyIndex, key) in client.orderedKeys {
                    if shouldStop { break }
                    var attempt = 0
                    while attempt < 2 {
                        attempt += 1
                        do {
                            let (instructions, input) = Self.responsesInput(messages, stripImages: stripImages)
                            var body: [String: Any] = ["model": model, "input": input,
                                                       "stream": true, "store": false]
                            if !instructions.isEmpty { body["instructions"] = instructions }
                            if let t = temperature { body["temperature"] = t }
                            if let tools, !tools.isEmpty {
                                body["tools"] = Self.responsesTools(tools)
                                body["tool_choice"] = "auto"
                                body["parallel_tool_calls"] = true
                            }
                            switch reasoningEffort {
                            case "none":
                                body["reasoning"] = ["effort": "none"]
                            case "low", "medium", "high":
                                body["reasoning"] = ["effort": reasoningEffort, "summary": "auto"]
                            case "max":
                                body["reasoning"] = ["effort": "high", "summary": "auto"]
                            default:
                                break
                            }
                            var r = try client.makeRequest("/responses", method: "POST", key: key)
                            r.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                            r.httpBody = try JSONSerialization.data(withJSONObject: body)

                            let (bytes, resp) = try await URLSession.shared.bytes(for: r)
                            if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
                                var data = Data()
                                for try await b in bytes {
                                    data.append(b)
                                    if data.count > 20000 { break }
                                }
                                throw APIError(message: APIClient.errorText(data), status: h.statusCode)
                            }

                            var gotAny = false
                            var yieldedContent = false
                            var raw = ""
                            var toolAcc: [String: ToolCall] = [:]
                            var toolOrder: [String] = []
                            func upsertTool(itemID: String, callID: String, name: String, arguments: String?) {
                                if toolAcc[itemID] == nil {
                                    toolAcc[itemID] = ToolCall(id: "", name: "", arguments: "")
                                    toolOrder.append(itemID)
                                }
                                if !callID.isEmpty { toolAcc[itemID]?.id = callID }
                                if !name.isEmpty { toolAcc[itemID]?.name = name }
                                if let arguments { toolAcc[itemID]?.arguments = arguments }
                            }
                            for try await line in bytes.lines {
                                try Task.checkCancellation()
                                let t = line.trimmingCharacters(in: .whitespaces)
                                guard t.hasPrefix("data:") else {
                                    if !t.isEmpty && raw.count < 200000 { raw += t + "\n" }
                                    continue
                                }
                                let payload = String(t.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                                if payload == "[DONE]" { break }
                                guard let d = payload.data(using: .utf8),
                                      let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
                                switch (obj["type"] as? String) ?? "" {
                                case "response.output_text.delta":
                                    if let s = obj["delta"] as? String, !s.isEmpty {
                                        gotAny = true; yielded = true; yieldedContent = true
                                        continuation.yield(.content(s))
                                    }
                                case "response.reasoning_summary_text.delta", "response.reasoning_text.delta":
                                    if let s = obj["delta"] as? String, !s.isEmpty {
                                        gotAny = true; yielded = true
                                        continuation.yield(.reasoning(s))
                                    }
                                case "response.output_item.added", "response.output_item.done":
                                    guard let item = obj["item"] as? [String: Any] else { break }
                                    if (item["type"] as? String) == "function_call" {
                                        let itemID = (item["id"] as? String) ?? (item["call_id"] as? String) ?? UUID().uuidString
                                        upsertTool(itemID: itemID,
                                                   callID: (item["call_id"] as? String) ?? "",
                                                   name: (item["name"] as? String) ?? "",
                                                   arguments: item["arguments"] as? String)
                                        gotAny = true; yielded = true
                                    } else if (item["type"] as? String) == "message", !yieldedContent,
                                              let parts = item["content"] as? [[String: Any]] {
                                        // 个别中转只给最终整段、不发 delta
                                        let text = parts.compactMap { p -> String? in
                                            ((p["type"] as? String) == "output_text") ? (p["text"] as? String) : nil
                                        }.joined()
                                        if !text.isEmpty {
                                            gotAny = true; yielded = true; yieldedContent = true
                                            continuation.yield(.content(text))
                                        }
                                    }
                                case "response.function_call_arguments.delta":
                                    if let itemID = obj["item_id"] as? String,
                                       let s = obj["delta"] as? String {
                                        if toolAcc[itemID] == nil {
                                            upsertTool(itemID: itemID, callID: "", name: "", arguments: "")
                                        }
                                        toolAcc[itemID]?.arguments += s
                                        gotAny = true; yielded = true
                                    }
                                case "response.function_call_arguments.done":
                                    if let itemID = obj["item_id"] as? String,
                                       let s = obj["arguments"] as? String {
                                        upsertTool(itemID: itemID, callID: "", name: "", arguments: s)
                                    }
                                case "response.completed", "response.incomplete":
                                    if let respObj = obj["response"] as? [String: Any] {
                                        if let u = respObj["usage"] as? [String: Any] {
                                            let pt = (u["input_tokens"] as? Int) ?? 0
                                            let ct = (u["output_tokens"] as? Int) ?? 0
                                            if pt > 0 || ct > 0 {
                                                continuation.yield(.usage(prompt: pt, completion: ct))
                                            }
                                        }
                                        if (obj["type"] as? String) == "response.incomplete" {
                                            let reason = ((respObj["incomplete_details"] as? [String: Any])?["reason"] as? String) ?? "length"
                                            continuation.yield(.finish(reason))
                                        } else {
                                            continuation.yield(.finish(toolAcc.isEmpty ? "stop" : "tool_calls"))
                                        }
                                    }
                                case "response.failed", "error":
                                    throw APIError(message: APIClient.errorText(d))
                                default:
                                    break
                                }
                            }

                            // 个别中转不流式、直接返回整段 JSON
                            if !gotAny {
                                let d = Data(raw.utf8)
                                if let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                                   let output = obj["output"] as? [[String: Any]] {
                                    for item in output {
                                        if (item["type"] as? String) == "message",
                                           let parts = item["content"] as? [[String: Any]] {
                                            let text = parts.compactMap { p -> String? in
                                                ((p["type"] as? String) == "output_text") ? (p["text"] as? String) : nil
                                            }.joined()
                                            if !text.isEmpty {
                                                yielded = true
                                                continuation.yield(.content(text))
                                            }
                                        } else if (item["type"] as? String) == "function_call" {
                                            let itemID = (item["id"] as? String) ?? (item["call_id"] as? String) ?? UUID().uuidString
                                            upsertTool(itemID: itemID,
                                                       callID: (item["call_id"] as? String) ?? "",
                                                       name: (item["name"] as? String) ?? "",
                                                       arguments: item["arguments"] as? String)
                                            yielded = true
                                        }
                                    }
                                    if let u = obj["usage"] as? [String: Any] {
                                        continuation.yield(.usage(prompt: (u["input_tokens"] as? Int) ?? 0,
                                                                  completion: (u["output_tokens"] as? Int) ?? 0))
                                    }
                                } else if !raw.isEmpty {
                                    throw APIError(message: APIClient.errorText(d))
                                } else {
                                    throw APIError(message: "接口没有返回任何内容，检查一下模型名对不对")
                                }
                            }
                            if !toolAcc.isEmpty {
                                let calls = toolOrder.compactMap { toolAcc[$0] }.filter { !$0.name.isEmpty }
                                if !calls.isEmpty { continuation.yield(.toolCalls(calls)) }
                            }
                            client.markGoodKey(keyIndex)
                            continuation.finish()
                            return
                        } catch {
                            lastError = error
                            let cancelled = error is CancellationError
                                || (error as? URLError)?.code == .cancelled || Task.isCancelled
                            // 这家暂时不让发图片：去掉图片重试一次，
                            // 免得对话里带一张旧图就整段聊不了
                            if !cancelled, !yielded, !stripImages,
                               Self.messagesHaveImages(messages),
                               let e = error as? APIError,
                               e.message.contains("图片") || e.message.lowercased().contains("image") {
                                stripImages = true
                                continue
                            }
                            if cancelled || yielded || !APIClient.isRetryableWithAnotherKey(error) {
                                shouldStop = true
                            }
                            break
                        }
                    }
                }
                continuation.finish(throwing: lastError ?? APIError(message: "接口没有返回任何内容"))
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// 普通聊天接口（/chat/completions）流式
    func streamChat(model: String, messages: [[String: Any]], temperature: Double?, reasoningEffort: String = "auto", tools: [[String: Any]]? = nil) -> AsyncThrowingStream<StreamEvent, Error> {
        let client = self
        return AsyncThrowingStream { continuation in
            let task = Task {
                // 多把 sk 轮换：还没开始出字就失败（钥匙不对/余额不足/限流/服务器忙），
                // 自动换下一把重发；已经出字了就不再换，免得内容重复
                var yielded = false
                var lastError: Error?
                for (keyIndex, key) in client.orderedKeys {
                do {
                    var r = try client.makeRequest("/chat/completions", method: "POST", key: key)
                    r.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                    var body: [String: Any] = ["model": model, "messages": messages, "stream": true, "stream_options": ["include_usage": true]]
                    if let t = temperature { body["temperature"] = t }
                    if let tools { body["tools"] = tools; body["tool_choice"] = "auto" }
                    switch reasoningEffort {
                    case "none":
                        body["reasoning_effort"] = "none"
                        body["enable_thinking"] = false
                        body["thinking"] = ["type": "disabled"]
                    case "low", "medium", "high":
                        body["reasoning_effort"] = reasoningEffort
                        body["enable_thinking"] = true
                    case "max":
                        body["reasoning_effort"] = "high"
                        body["enable_thinking"] = true
                        body["thinking"] = ["type": "enabled", "budget_tokens": 32768]
                    default:
                        break
                    }
                    r.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, resp) = try await URLSession.shared.bytes(for: r)
                    if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
                        var data = Data()
                        for try await b in bytes {
                            data.append(b)
                            if data.count > 20000 { break }
                        }
                        throw APIError(message: APIClient.errorText(data), status: h.statusCode)
                    }

                    var gotAny = false
                    var raw = ""
                    var toolAcc: [Int: ToolCall] = [:]
                    for try await line in bytes.lines {
                        try Task.checkCancellation()
                        let t = line.trimmingCharacters(in: .whitespaces)
                        guard t.hasPrefix("data:") else {
                            if !t.isEmpty && raw.count < 200000 { raw += t + "\n" }
                            continue
                        }
                        let payload = String(t.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                        if payload == "[DONE]" { break }
                        guard let d = payload.data(using: .utf8),
                              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { continue }
                        if obj["error"] != nil { throw APIError(message: APIClient.errorText(d)) }
                        if let u = obj["usage"] as? [String: Any] {
                            let pt = (u["prompt_tokens"] as? Int) ?? 0
                            let ct = (u["completion_tokens"] as? Int) ?? 0
                            if pt > 0 || ct > 0 { continuation.yield(.usage(prompt: pt, completion: ct)) }
                        }
                        guard let choices = obj["choices"] as? [[String: Any]], let first = choices.first else { continue }
                        if let fr = first["finish_reason"] as? String, !fr.isEmpty {
                            continuation.yield(.finish(fr))
                        }
                        let delta = (first["delta"] as? [String: Any]) ?? (first["message"] as? [String: Any]) ?? [:]
                        if let rc = (delta["reasoning_content"] as? String) ?? (delta["reasoning"] as? String), !rc.isEmpty {
                            gotAny = true; yielded = true
                            continuation.yield(.reasoning(rc))
                        }
                        if let c = delta["content"] as? String, !c.isEmpty {
                            gotAny = true; yielded = true
                            continuation.yield(.content(c))
                        }
                        if let tcs = delta["tool_calls"] as? [[String: Any]] {
                            for tc in tcs {
                                let idx = (tc["index"] as? Int) ?? toolAcc.count
                                var cur = toolAcc[idx] ?? ToolCall(id: "", name: "", arguments: "")
                                if let id = tc["id"] as? String, !id.isEmpty { cur.id = id }
                                if let fn = tc["function"] as? [String: Any] {
                                    if let n = fn["name"] as? String, !n.isEmpty { cur.name += n }
                                    if let a = fn["arguments"] as? String { cur.arguments += a }
                                }
                                toolAcc[idx] = cur
                                gotAny = true; yielded = true
                            }
                        }
                    }

                    // 有些中转不支持流式，直接返回整段 JSON
                    if !gotAny {
                        let d = Data(raw.utf8)
                        if let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                           let choices = obj["choices"] as? [[String: Any]],
                           let msg = choices.first?["message"] as? [String: Any] {
                            if let rc = msg["reasoning_content"] as? String, !rc.isEmpty { yielded = true; continuation.yield(.reasoning(rc)) }
                            if let c = msg["content"] as? String { if !c.isEmpty { yielded = true }; continuation.yield(.content(c)) }
                            if let tcs = msg["tool_calls"] as? [[String: Any]] {
                                for (i, tc) in tcs.enumerated() {
                                    let fn = (tc["function"] as? [String: Any]) ?? [:]
                                    toolAcc[i] = ToolCall(id: (tc["id"] as? String) ?? "",
                                                          name: (fn["name"] as? String) ?? "",
                                                          arguments: (fn["arguments"] as? String) ?? "")
                                }
                            }
                            if let u = obj["usage"] as? [String: Any] {
                                continuation.yield(.usage(prompt: (u["prompt_tokens"] as? Int) ?? 0,
                                                          completion: (u["completion_tokens"] as? Int) ?? 0))
                            }
                            if let fr = choices.first?["finish_reason"] as? String { continuation.yield(.finish(fr)) }
                        } else if !raw.isEmpty {
                            throw APIError(message: APIClient.errorText(d))
                        } else {
                            throw APIError(message: "接口没有返回任何内容，检查一下模型名对不对")
                        }
                    }
                    if !toolAcc.isEmpty {
                        let calls = toolAcc.keys.sorted().map { toolAcc[$0]! }.filter { !$0.name.isEmpty }
                        if !calls.isEmpty { continuation.yield(.toolCalls(calls)) }
                    }
                    client.markGoodKey(keyIndex)
                    continuation.finish()
                    return
                } catch {
                    lastError = error
                    let cancelled = error is CancellationError
                        || (error as? URLError)?.code == .cancelled || Task.isCancelled
                    if cancelled || yielded || !APIClient.isRetryableWithAnotherKey(error) {
                        break
                    }
                    // 还没出字且换钥匙可能有用：继续下一把
                }
                }
                continuation.finish(throwing: lastError ?? APIError(message: "接口没有返回任何内容"))
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

// MARK: - Video generation

/// 免费图源兜底：sk 生不了图时也不让用户空手——先免费生图，失败再找真实照片
enum FreeImage {
    static let subjects: [(String, String)] = [
        ("小猫", "cat"), ("猫", "cat"), ("小狗", "dog"), ("狗", "dog"), ("熊猫", "panda"),
        ("兔子", "rabbit"), ("鸟", "bird"), ("鱼", "fish"), ("马", "horse"), ("花", "flower"),
        ("山", "mountain"), ("海", "ocean"), ("湖", "lake"), ("雪", "snow"), ("雨", "rain"),
        ("城市", "city"), ("森林", "forest"), ("日落", "sunset"), ("星空", "starry sky"),
        ("月亮", "moon"), ("太阳", "sun"), ("汽车", "car"), ("飞机", "airplane"),
        ("美食", "food"), ("咖啡", "coffee"), ("蛋糕", "cake"), ("女孩", "girl"),
        ("男孩", "boy"), ("风景", "landscape"), ("建筑", "architecture"), ("桥", "bridge")
    ]

    static func keyword(_ prompt: String) -> String {
        for (cn, en) in subjects where prompt.contains(cn) { return en }
        let words = prompt.components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { $0.count > 1 && $0.allSatisfy { $0.isASCII } }
        return words.isEmpty ? prompt : words.joined(separator: " ")
    }

    private static func get(_ url: URL, timeout: TimeInterval = 60) async -> Data? {
        var req = URLRequest(url: url, timeoutInterval: timeout)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
                     forHTTPHeaderField: "User-Agent")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, http.statusCode == 200,
              data.count > 5000 else { return nil }
        return data
    }

    private static func isImage(_ d: Data) -> Bool {
        guard d.count > 4 else { return false }
        return (d[0] == 0xFF && d[1] == 0xD8) || (d[0] == 0x89 && d[1] == 0x50)
            || (d[0] == 0x47 && d[1] == 0x49) || (d[0] == 0x52 && d[1] == 0x49)
    }

    static func fetch(prompt: String, size: String) async -> Data? {
        let parts = size.split(separator: "x").compactMap { Int($0) }
        let w = parts.first ?? 1024, h = parts.count > 1 ? parts[1] : 1024
        // 1) 免费生图（按提示词生成）
        let seed = Int.random(in: 1...999999)
        let enc = prompt.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? prompt
        if let u = URL(string: "https://image.pollinations.ai/prompt/\(enc)?width=\(w)&height=\(h)&nologo=true&seed=\(seed)"),
           let d = await get(u, timeout: 90), isImage(d) { return d }
        // 2) Openverse 真实照片（按主题搜）
        let kw = keyword(prompt)
        let kwEnc = kw.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? kw
        if let u = URL(string: "https://api.openverse.org/v1/images/?q=\(kwEnc)&page_size=5&filter_dead=false"),
           let d = await get(u, timeout: 30),
           let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
           let results = obj["results"] as? [[String: Any]] {
            for r in results.shuffled() {
                if let s = r["url"] as? String, let iu = URL(string: s),
                   let img = await get(iu, timeout: 30), isImage(img) { return img }
            }
        }
        // 3) 实在不行给一张随机风景图，总比没有强
        if let u = URL(string: "https://picsum.photos/\(w)/\(h)?random=\(seed)"),
           let d = await get(u, timeout: 30), isImage(d) { return d }
        return nil
    }
}

enum ImageModelPicker {
    static let keywords = ["gpt-image", "seedream", "dall-e", "flux", "imagen",
                           "stable-diffusion", "sdxl", "midjourney", "ideogram",
                           "recraft", "kolors", "cogview", "image"]
    /// 挑版本最高的生图模型（如 gpt-image-2.6-sunburst 优先于 gpt-image-1）
    static func pick(from models: [String]) -> String? {
        for kw in keywords {
            let cands = models.filter { $0.lowercased().contains(kw) }
            if !cands.isEmpty {
                return cands.max { (versionKey($0).first ?? 0, versionKey($0).dropFirst().first ?? 0) < (versionKey($1).first ?? 0, versionKey($1).dropFirst().first ?? 0) }
            }
        }
        return nil
    }
    static func versionKey(_ name: String) -> [Double] {
        name.split(whereSeparator: { !$0.isNumber && $0 != "." })
            .compactMap { Double($0) }
    }
}

enum VideoModelPicker {
    static let keywords = ["sora", "veo", "kling", "runway", "pika", "luma", "hailuo",
                           "minimax-video", "wan2", "wanx", "cogvideo", "hunyuanvideo",
                           "seedance", "vidu", "video"]
    /// 从模型列表里挑第一个像生视频模型的；挑不到返回 nil
    static func pick(from models: [String]) -> String? {
        for kw in keywords {
            if let m = models.first(where: { $0.lowercased().contains(kw) }) { return m }
        }
        return nil
    }
}

struct VideoJob {
    var id: String
    var status: String
    var progress: Int? = nil
    var url: String? = nil
}

extension APIClient {
    private func jsonRequest(_ path: String, method: String, body: [String: Any]? = nil) async throws -> [String: Any] {
        var lastError: Error?
        for (idx, key) in orderedKeys {
            do {
                var r = try makeRequest(path, method: method, key: key)
                if let body { r.httpBody = try JSONSerialization.data(withJSONObject: body) }
                let (data, resp) = try await URLSession.shared.data(for: r)
                if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
                    throw APIError(message: APIClient.errorText(data), status: h.statusCode)
                }
                guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    throw APIError(message: "返回格式看不懂：" + APIClient.errorText(data))
                }
                if obj["error"] != nil { throw APIError(message: APIClient.errorText(data)) }
                markGoodKey(idx)
                return obj
            } catch {
                lastError = error
                if !APIClient.isRetryableWithAnotherKey(error) { throw error }
            }
        }
        throw lastError ?? APIError(message: "接口没返回内容")
    }

    private func parseJob(_ obj: [String: Any]) -> VideoJob {
        let inner = (obj["data"] as? [String: Any]) ?? obj
        var url: String? = nil
        for key in ["video_url", "url", "download_url", "output_url", "result_url"] {
            if let v = inner[key] as? String, v.hasPrefix("http") { url = v; break }
        }
        if url == nil, let arr = inner["data"] as? [[String: Any]], let v = arr.first?["url"] as? String { url = v }
        if url == nil, let out = inner["output"] as? [String: Any], let v = out["url"] as? String { url = v }
        if url == nil, let out = inner["output"] as? [String], let v = out.first, v.hasPrefix("http") { url = v }
        let id = (inner["id"] as? String) ?? (inner["task_id"] as? String) ?? (obj["id"] as? String) ?? ""
        let status = ((inner["status"] as? String) ?? (obj["status"] as? String) ?? "").lowercased()
        let progress = (inner["progress"] as? Int) ?? (obj["progress"] as? Int)
        return VideoJob(id: id, status: status, progress: progress, url: url)
    }

    /// 只支持 Responses 接口的中转：用流式接口把回复文字收齐（生图/生视频走聊天通道时用）
    func responsesText(model: String, messages: [[String: Any]]) async throws -> String {
        var out = ""
        for try await ev in streamResponses(model: model, messages: messages, temperature: nil) {
            if case .content(let s) = ev { out += s }
        }
        return out
    }

    func generateImage(model: String, prompt: String, size: String) async throws -> Data {
        var body: [String: Any] = ["model": model, "prompt": prompt, "n": 1]
        if !size.isEmpty { body["size"] = size }
        body["response_format"] = "b64_json"
        var obj: [String: Any]
        do {
            obj = try await jsonRequest("/images/generations", method: "POST", body: body)
        } catch let e as APIError where e.status == 400 || e.status == 404 || e.status == 405 || e.status == 422 {
            body.removeValue(forKey: "response_format")
            body.removeValue(forKey: "size")
            obj = try await jsonRequest("/images/generations", method: "POST", body: body)
        } catch {
            // 有些中转站生图接口没开分组权限，但聊天接口能出图，换聊天接口再试
            return try await imageViaChat(model: model, prompt: prompt, size: size)
        }
        if let arr = obj["data"] as? [[String: Any]], let first = arr.first {
            if let b64 = first["b64_json"] as? String,
               let data = Data(base64Encoded: b64), data.count > 1000 {
                return data
            }
            if let urlStr = first["url"] as? String, let url = URL(string: urlStr) {
                let (data, _) = try await URLSession.shared.data(from: url)
                if data.count > 1000 { return data }
            }
        }
        // 有些中转站把图片放在聊天式回复里
        let text = Self.chatText(obj)
        if let m = text.range(of: #"data:image/[^;]+;base64,([A-Za-z0-9+/=]+)"#, options: .regularExpression) {
            let b64 = String(text[m]).components(separatedBy: ",").last ?? ""
            if let data = Data(base64Encoded: b64), data.count > 1000 { return data }
        }
        if let m = text.range(of: #"https?://[^\s)\]]+\.(png|jpg|jpeg|webp)[^\s)\]]*"#, options: .regularExpression),
           let url = URL(string: String(text[m])) {
            let (data, _) = try await URLSession.shared.data(from: url)
            if data.count > 1000 { return data }
        }
        throw APIError(message: "接口没返回图片，可能是这个模型不能生图，或者余额不足")
    }

    func imageViaChat(model: String, prompt: String, size: String) async throws -> Data {
        let ask = "请生成一张图片：\(prompt)\n规格：\(size)。请直接输出图片，不要只回复文字描述。"
        let text: String
        if learnedResponsesOnly {
            text = try await responsesText(model: model,
                                           messages: [["role": "user", "content": ask]])
        } else {
            do {
                let obj = try await jsonRequest("/chat/completions", method: "POST",
                    body: ["model": model,
                           "messages": [["role": "user", "content": ask]]])
                text = Self.chatText(obj)
            } catch {
                guard Self.isResponsesOnlyError(error) else { throw error }
                markResponsesOnly()
                text = try await responsesText(model: model,
                                               messages: [["role": "user", "content": ask]])
            }
        }
        if let m = text.range(of: #"data:image/[^;]+;base64,([A-Za-z0-9+/=]+)"#, options: .regularExpression) {
            let b64 = String(text[m]).components(separatedBy: ",").last ?? ""
            if let data = Data(base64Encoded: b64), data.count > 1000 { return data }
        }
        if let m = text.range(of: #"https?://[^\s)\]]+\.(png|jpg|jpeg|webp)[^\s)\]]*"#, options: .regularExpression),
           let url = URL(string: String(text[m])) {
            let (data, _) = try await URLSession.shared.data(from: url)
            if data.count > 1000 { return data }
        }
        if text.lowercased().contains("not enabled") || text.contains("没开") || text.contains("未开通") {
            throw APIError(message: "这家接口没给你的账号开生图权限（模型列表里有，但分组没开通）。去中转站后台看看能不能开生图分组，或者换一家有生图权限的 sk。")
        }
        throw APIError(message: "这家接口没给你的账号开生图权限（模型列表里有，但分组没开通）。去中转站后台看看能不能开生图分组，或者换一家有生图权限的 sk。")
    }

    func createVideo(model: String, prompt: String, size: String, seconds: Int, image: Data?) async throws -> VideoJob {
        var body: [String: Any] = ["model": model, "prompt": prompt]
        if !size.isEmpty { body["size"] = size }
        if seconds > 0 { body["seconds"] = seconds; body["duration"] = seconds }
        if let image {
            body["image"] = "data:image/jpeg;base64," + image.base64EncodedString()
            body["image_url"] = "data:image/jpeg;base64," + image.base64EncodedString()
        }
        do {
            return parseJob(try await jsonRequest("/videos", method: "POST", body: body))
        } catch let e as APIError where e.status == 404 || e.status == 405 {
            do {
                return parseJob(try await jsonRequest("/video/generations", method: "POST", body: body))
            } catch let e2 as APIError where e2.status == 404 || e2.status == 405 {
                throw APIError(message: "没有可用的视频模型")
            }
        }
    }

    /// 有些中转站的视频是在聊天里生成的：发一条聊天请求，回复里带视频链接或 base64
    func videoViaChat(model: String, prompt: String, size: String, seconds: Int, image: Data?) async throws -> VideoJob {
        var content: [[String: Any]] = [["type": "text",
            "text": "请生成一个视频：\(prompt)\n规格：\(size)，约 \(seconds) 秒。请直接输出视频文件，不要只回复文字描述。"]]
        if let image {
            content.append(["type": "image_url",
                            "image_url": ["url": "data:image/jpeg;base64," + image.base64EncodedString()]])
        }
        let text: String
        if learnedResponsesOnly {
            text = try await responsesText(model: model,
                                           messages: [["role": "user", "content": content]])
        } else {
            do {
                let obj = try await jsonRequest("/chat/completions", method: "POST",
                                                body: ["model": model,
                                                       "messages": [["role": "user", "content": content]]])
                text = Self.chatText(obj)
            } catch {
                guard Self.isResponsesOnlyError(error) else { throw error }
                markResponsesOnly()
                text = try await responsesText(model: model,
                                               messages: [["role": "user", "content": content]])
            }
        }
        if let url = Self.firstVideoURL(in: text) {
            return VideoJob(id: "", status: "completed", progress: 100, url: url)
        }
        if let data = Self.embeddedVideo(in: text), data.count > 10000 {
            let name = try VideoFiles.save(data)
            return VideoJob(id: "", status: "completed", progress: 100, url: "file:" + name)
        }
        let shown = text.trimmed.isEmpty ? "（空回复）" : String(text.prefix(300))
        throw APIError(message: "这套 sk 的接口没有生视频通道，聊天通道也只回了文字，没给视频。模型在 ChatGPT 里能生视频，是因为 ChatGPT 后台另外挂了生视频工具；这个中转站只转了聊天。模型原话：\(shown)")
    }

    static func chatText(_ obj: [String: Any]) -> String {
        guard let choices = obj["choices"] as? [[String: Any]],
              let msg = choices.first?["message"] as? [String: Any] else { return "" }
        if let t = msg["content"] as? String { return t }
        if let parts = msg["content"] as? [[String: Any]] {
            return parts.compactMap { ($0["text"] as? String) ?? ($0["video_url"] as? [String: Any])?["url"] as? String }
                .joined(separator: "\n")
        }
        return ""
    }

    static func firstVideoURL(in text: String) -> String? {
        let pattern = #"https?://[^\s"'<>\])}]+"#
        guard let re = try? NSRegularExpression(pattern: pattern) else { return nil }
        let ns = text as NSString
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            let u = ns.substring(with: m.range)
            let low = u.lowercased()
            if low.contains(".mp4") || low.contains(".mov") || low.contains(".webm")
                || low.contains("video") || low.contains("/files/") || low.contains("download") {
                return u
            }
        }
        return nil
    }

    static func embeddedVideo(in text: String) -> Data? {
        guard let r = text.range(of: "base64,") else { return nil }
        let tail = text[r.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "+" || $0 == "/" || $0 == "=" }
        guard tail.count > 20000 else { return nil }
        return Data(base64Encoded: String(tail))
    }

    func videoStatus(id: String) async throws -> VideoJob {
        do {
            return parseJob(try await jsonRequest("/videos/\(id)", method: "GET"))
        } catch let e as APIError where e.status == 404 || e.status == 405 {
            return parseJob(try await jsonRequest("/video/generations/\(id)", method: "GET"))
        }
    }

    func downloadVideo(job: VideoJob) async throws -> Data {
        if let u = job.url, u.hasPrefix("file:") {
            return try Data(contentsOf: VideoFiles.url(String(u.dropFirst(5))))
        }
        if let u = job.url, let url = URL(string: u) {
            let (data, resp) = try await URLSession.shared.data(from: url)
            if let h = resp as? HTTPURLResponse, (200..<300).contains(h.statusCode), data.count > 10000 {
                return data
            }
        }
        for path in ["/videos/\(job.id)/content", "/videos/\(job.id)/download"] {
            if let r = try? makeRequest(path, method: "GET"),
               let (data, resp) = try? await URLSession.shared.data(for: r),
               let h = resp as? HTTPURLResponse, (200..<300).contains(h.statusCode), data.count > 10000 {
                return data
            }
        }
        throw APIError(message: "视频生成好了，但下载不下来（接口没给下载地址）")
    }
}

enum VideoFiles {
    static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("videos", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    static func save(_ data: Data, ext: String = "mp4") throws -> String {
        let name = UUID().uuidString + "." + ext
        try data.write(to: dir.appendingPathComponent(name))
        return name
    }
    static func url(_ name: String) -> URL { dir.appendingPathComponent(name) }
}

struct VideoBubble: View {
    let fileName: String
    @State private var player: AVPlayer?
    @State private var saved = false
    @State private var saveError: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            VideoPlayer(player: player)
                .frame(width: 260, height: 300)
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .onAppear {
                    if player == nil { player = AVPlayer(url: VideoFiles.url(fileName)) }
                }
            HStack(spacing: 12) {
                Button {
                    saveToAlbum()
                } label: {
                    Label(saved ? "已存相册" : "存到相册", systemImage: saved ? "checkmark.circle.fill" : "square.and.arrow.down")
                        .font(.caption)
                }
                .glassButton()
                .controlSize(.small)
                ShareLink(item: VideoFiles.url(fileName)) {
                    Label("分享", systemImage: "square.and.arrow.up").font(.caption)
                }
                .glassButton()
                .controlSize(.small)
            }
            if let e = saveError {
                Text(e).font(.caption2).foregroundColor(.red)
            }
        }
    }

    private func saveToAlbum() {
        let url = VideoFiles.url(fileName)
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                DispatchQueue.main.async { saveError = "没给相册权限，去设置里打开" }
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetChangeRequest.creationRequestForAssetFromVideo(atFileURL: url)
            }) { ok, err in
                DispatchQueue.main.async {
                    if ok { saved = true } else { saveError = err?.localizedDescription ?? "存相册失败" }
                }
            }
        }
    }
}

// MARK: - Store

@MainActor
final class ChatStore: ObservableObject {
    @Published var conversations: [Conversation] = []
    /// 正在生成的任务放在这里，退出聊天页面也不会断
    @Published var streamTask: Task<Void, Never>?
    var streamingConversationID: UUID?

    private let fileURL: URL = FileManager.default
        .urls(for: .documentDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("conversations.json")

    init() {
        if let d = try? Data(contentsOf: fileURL),
           let c = try? JSONDecoder().decode([Conversation].self, from: d) {
            conversations = c
        }
    }

    func save() {
        let snapshot = conversations
        let url = fileURL
        DispatchQueue.global(qos: .utility).async {
            if let d = try? JSONEncoder().encode(snapshot) {
                try? d.write(to: url, options: .atomic)
            }
        }
    }

    func newConversation() -> Conversation {
        if let first = conversations.first, first.messages.isEmpty { return first }
        let c = Conversation()
        conversations.insert(c, at: 0)
        save()
        return c
    }

    /// 给对话设助手预设（点同一个再点一次取消）
    func setPreset(_ id: UUID, preset: AssistantPreset) {
        guard let i = conversations.firstIndex(where: { $0.id == id }) else { return }
        if conversations[i].presetName == preset.name {
            conversations[i].presetName = nil
            conversations[i].presetPrompt = nil
            if conversations[i].messages.isEmpty { conversations[i].title = "新对话" }
        } else {
            conversations[i].presetName = preset.name
            conversations[i].presetPrompt = preset.prompt
            if conversations[i].messages.isEmpty { conversations[i].title = preset.name }
        }
        save()
    }

    func rename(_ id: UUID, to title: String) {
        let t = title.trimmed
        guard !t.isEmpty, let i = conversations.firstIndex(where: { $0.id == id }) else { return }
        conversations[i].title = t
        save()
    }

    func delete(at offsets: IndexSet) {
        conversations.remove(atOffsets: offsets)
        save()
    }

    func deleteAll() {
        conversations.removeAll()
        save()
    }

    func index(of id: UUID) -> Int? {
        conversations.firstIndex { $0.id == id }
    }
}

// MARK: - Attachments

enum LoadedItem {
    case image(Data)
    case attachment(Attachment)
}

struct VideoTransfer: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { v in
            SentTransferredFile(v.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dst = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + "." + ext)
            try FileManager.default.copyItem(at: received.file, to: dst)
            return VideoTransfer(url: dst)
        }
    }
}

enum AttachmentLoader {
    static let maxChars = 120_000

    static func clip(_ s: String) -> String {
        if s.count <= maxChars { return s }
        return String(s.prefix(maxChars)) + "\n……（文件太长，后面的内容已截掉）"
    }

    static func image(from data: Data) -> Data? {
        guard let ui = UIImage(data: data) else { return nil }
        return ui.downscaled(maxSide: 1536).jpegData(compressionQuality: 0.8)
    }

    static func load(url: URL) async throws -> LoadedItem {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let name = url.lastPathComponent
        let ext = url.pathExtension.lowercased()
        let type = UTType(filenameExtension: ext) ?? .data

        if type.conforms(to: .image) {
            let d = try Data(contentsOf: url)
            guard let j = image(from: d) else { throw APIError(message: "图片读不出来：\(name)") }
            return .image(j)
        }

        if type.conforms(to: .movie) || type.conforms(to: .audiovisualContent) {
            let tmp = FileManager.default.temporaryDirectory
                .appendingPathComponent(UUID().uuidString + "." + (ext.isEmpty ? "mov" : ext))
            try FileManager.default.copyItem(at: url, to: tmp)
            defer { try? FileManager.default.removeItem(at: tmp) }
            return .attachment(try await video(at: tmp, name: name))
        }

        if type.conforms(to: .pdf) {
            guard let doc = PDFDocument(url: url) else { throw APIError(message: "PDF 打不开：\(name)") }
            var text = ""
            for i in 0..<doc.pageCount {
                if let t = doc.page(at: i)?.string { text += t + "\n" }
                if text.count > maxChars { break }
            }
            if text.trimmed.isEmpty {
                throw APIError(message: "这个 PDF 里没有能读的文字（可能是扫描件），可以截图当图片发")
            }
            return .attachment(Attachment(name: name, kind: "file", text: clip(text), note: "PDF \(doc.pageCount) 页"))
        }

        if ["docx", "xlsx", "pptx"].contains(ext) {
            let d = try Data(contentsOf: url)
            if d.count > 30_000_000 { throw APIError(message: "\(name) 太大了（超过 30MB）") }
            let text = try OfficeReader.text(from: d, ext: ext)
            if text.trimmed.isEmpty { throw APIError(message: "\(name) 里没读到文字") }
            return .attachment(Attachment(name: name, kind: "file", text: clip(text),
                                          note: ext == "docx" ? "Word" : (ext == "xlsx" ? "Excel" : "PPT")))
        }
        if ["doc", "xls", "ppt", "pages", "numbers", "key", "zip", "rar", "7z"].contains(ext) {
            throw APIError(message: "\(name)：这是老格式（.doc/.xls/.ppt）或压缩包，读不了。在电脑上另存为 .docx/.xlsx/.pptx 或导出 PDF 再发")
        }

        let d = try Data(contentsOf: url)
        if d.count > 20_000_000 { throw APIError(message: "\(name) 太大了（超过 20MB）") }
        if type.conforms(to: .rtf),
           let attr = try? NSAttributedString(data: d, options: [.documentType: NSAttributedString.DocumentType.rtf], documentAttributes: nil) {
            return .attachment(Attachment(name: name, kind: "file", text: clip(attr.string)))
        }
        if d.prefix(8000).contains(0) {
            throw APIError(message: "\(name)：这是二进制文件，读不了。能读：文本、代码、CSV、JSON、PDF、图片、视频")
        }
        let gb = String.Encoding(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue)))
        guard let text = String(data: d, encoding: .utf8) ?? String(data: d, encoding: gb) else {
            throw APIError(message: "\(name)：文字编码认不出来")
        }
        return .attachment(Attachment(name: name, kind: "file", text: clip(text)))
    }

    static func video(at url: URL, name: String, maxFrames: Int = 8) async throws -> Attachment {
        let asset = AVURLAsset(url: url)
        let seconds = try await asset.load(.duration).seconds
        guard seconds.isFinite, seconds > 0 else { throw APIError(message: "视频读不出来：\(name)") }
        let gen = AVAssetImageGenerator(asset: asset)
        gen.appliesPreferredTrackTransform = true
        gen.maximumSize = CGSize(width: 1024, height: 1024)
        let tol = CMTime(seconds: 0.3, preferredTimescale: 600)
        gen.requestedTimeToleranceBefore = tol
        gen.requestedTimeToleranceAfter = tol
        let n = min(maxFrames, max(1, Int(seconds.rounded(.up))))
        var frames: [Data] = []
        for i in 0..<n {
            let t = CMTime(seconds: seconds * (Double(i) + 0.5) / Double(n), preferredTimescale: 600)
            if let result = try? await gen.image(at: t),
               let j = UIImage(cgImage: result.image).jpegData(compressionQuality: 0.7) {
                frames.append(j)
            }
        }
        guard !frames.isEmpty else { throw APIError(message: "视频画面截不出来：\(name)") }
        var saved: String? = nil
        if let data = try? Data(contentsOf: url), data.count < 200 * 1024 * 1024 {
            saved = try? VideoFiles.save(data, ext: url.pathExtension.isEmpty ? "mp4" : url.pathExtension)
        }
        return Attachment(name: name, kind: "video", frames: frames,
                          note: "时长约 \(Int(seconds.rounded())) 秒，均匀截了 \(frames.count) 张画面，声音没有分析",
                          videoFile: saved)
    }
}

// MARK: - Office (docx / xlsx / pptx)

enum ZipReader {
    struct Entry { let name: String; let method: UInt16; let offset: Int; let compressed: Int }

    static func entries(_ d: Data) -> [Entry] {
        let b = [UInt8](d)
        guard b.count > 22 else { return [] }
        func u16(_ i: Int) -> Int { i + 1 < b.count ? Int(b[i]) | Int(b[i + 1]) << 8 : 0 }
        func u32(_ i: Int) -> Int { i + 3 < b.count ? Int(b[i]) | Int(b[i + 1]) << 8 | Int(b[i + 2]) << 16 | Int(b[i + 3]) << 24 : 0 }
        var eocd = -1
        var i = b.count - 22
        while i >= 0 && b.count - i < 66000 {
            if b[i] == 0x50 && b[i + 1] == 0x4B && b[i + 2] == 0x05 && b[i + 3] == 0x06 { eocd = i; break }
            i -= 1
        }
        guard eocd >= 0 else { return [] }
        let count = u16(eocd + 10)
        var p = u32(eocd + 16)
        var out: [Entry] = []
        for _ in 0..<count {
            guard p + 46 <= b.count, b[p] == 0x50, b[p + 1] == 0x4B, b[p + 2] == 0x01, b[p + 3] == 0x02 else { break }
            let method = UInt16(u16(p + 10))
            let comp = u32(p + 20)
            let nameLen = u16(p + 28)
            let extraLen = u16(p + 30)
            let commentLen = u16(p + 32)
            let local = u32(p + 42)
            let nameStart = p + 46
            let name = String(bytes: b[nameStart..<min(b.count, nameStart + nameLen)], encoding: .utf8) ?? ""
            out.append(Entry(name: name, method: method, offset: local, compressed: comp))
            p = nameStart + nameLen + extraLen + commentLen
        }
        return out
    }

    static func data(_ d: Data, entry: Entry) -> Data? {
        let b = [UInt8](d)
        func u16(_ i: Int) -> Int { i + 1 < b.count ? Int(b[i]) | Int(b[i + 1]) << 8 : 0 }
        let p = entry.offset
        guard p + 30 <= b.count, b[p] == 0x50, b[p + 1] == 0x4B, b[p + 2] == 0x03, b[p + 3] == 0x04 else { return nil }
        let start = p + 30 + u16(p + 26) + u16(p + 28)
        let end = min(b.count, start + entry.compressed)
        guard start < end else { return nil }
        let raw = Data(b[start..<end])
        if entry.method == 0 { return raw }
        if entry.method == 8 { return inflate(raw) }
        return nil
    }

    static func inflate(_ raw: Data) -> Data? {
        var capacity = max(65536, raw.count * 8)
        for _ in 0..<6 {
            var out = Data(count: capacity)
            let written: Int = out.withUnsafeMutableBytes { dst -> Int in
                guard let dstBase = dst.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                return raw.withUnsafeBytes { src -> Int in
                    guard let srcBase = src.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return 0 }
                    var stream = compression_stream(dst_ptr: dstBase, dst_size: capacity,
                                                    src_ptr: srcBase, src_size: raw.count, state: nil)
                    guard compression_stream_init(&stream, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) == COMPRESSION_STATUS_OK else { return 0 }
                    defer { compression_stream_destroy(&stream) }
                    let status = compression_stream_process(&stream, Int32(COMPRESSION_STREAM_FINALIZE.rawValue))
                    if status == COMPRESSION_STATUS_END || status == COMPRESSION_STATUS_OK {
                        return capacity - stream.dst_size
                    }
                    return -1
                }
            }
            if written > 0 { return out.prefix(written) }
            if written == 0 { return nil }
            capacity *= 4
            if capacity > 200_000_000 { return nil }
        }
        return nil
    }
}

enum OfficeReader {
    static func text(from d: Data, ext: String) throws -> String {
        let entries = ZipReader.entries(d)
        guard !entries.isEmpty else { throw APIError(message: "这个文件打不开，可能不是真正的 Office 文件") }
        func part(_ name: String) -> String? {
            guard let e = entries.first(where: { $0.name == name }),
                  let raw = ZipReader.data(d, entry: e) else { return nil }
            return String(data: raw, encoding: .utf8)
        }
        func parts(matching: (String) -> Bool) -> [String] {
            entries.filter { matching($0.name) }
                .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                .compactMap { e in ZipReader.data(d, entry: e).flatMap { String(data: $0, encoding: .utf8) } }
        }

        switch ext {
        case "docx":
            guard let xml = part("word/document.xml") else { throw APIError(message: "Word 文件里找不到正文") }
            return strip(xml, paragraphTags: ["w:p"], breakTags: ["w:br", "w:tab"])
        case "pptx":
            let slides = parts { $0.hasPrefix("ppt/slides/slide") && $0.hasSuffix(".xml") }
            guard !slides.isEmpty else { throw APIError(message: "PPT 里找不到幻灯片") }
            return slides.enumerated().map { i, xml in
                "【第 \(i + 1) 页】\n" + strip(xml, paragraphTags: ["a:p"], breakTags: ["a:br"])
            }.joined(separator: "\n\n")
        case "xlsx":
            var shared: [String] = []
            if let xml = part("xl/sharedStrings.xml") {
                for si in xml.components(separatedBy: "</si>") {
                    shared.append(textRuns(si).joined())
                }
            }
            let sheets = parts { $0.hasPrefix("xl/worksheets/sheet") && $0.hasSuffix(".xml") }
            guard !sheets.isEmpty else { throw APIError(message: "Excel 里找不到工作表") }
            return sheets.enumerated().map { i, xml in
                "【工作表 \(i + 1)】\n" + sheetText(xml, shared: shared)
            }.joined(separator: "\n\n")
        default:
            throw APIError(message: "不支持的格式")
        }
    }

    static func textRuns(_ xml: String) -> [String] {
        var out: [String] = []
        let ns = xml as NSString
        if let re = try? NSRegularExpression(pattern: "<(?:\\w+:)?t(?:\\s[^>]*)?>([^<]*)</(?:\\w+:)?t>") {
            for m in re.matches(in: xml, range: NSRange(location: 0, length: ns.length)) where m.numberOfRanges > 1 {
                out.append(unescape(ns.substring(with: m.range(at: 1))))
            }
        }
        return out
    }

    static func strip(_ xml: String, paragraphTags: [String], breakTags: [String]) -> String {
        var x = xml
        for t in paragraphTags { x = x.replacingOccurrences(of: "</\(t)>", with: "\n") }
        for t in breakTags {
            x = x.replacingOccurrences(of: "<\(t)/>", with: "\n")
            x = x.replacingOccurrences(of: "<\(t) />", with: "\n")
        }
        // 只保留文字节点
        var out = ""
        var rest = x[...]
        while let open = rest.range(of: "<") {
            out += unescape(String(rest[..<open.lowerBound]))
            guard let close = rest.range(of: ">", range: open.upperBound..<rest.endIndex) else { break }
            rest = rest[close.upperBound...]
        }
        out += unescape(String(rest))
        return out.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
            .joined(separator: "\n")
    }

    static func sheetText(_ xml: String, shared: [String]) -> String {
        var lines: [String] = []
        let ns = xml as NSString
        guard let rowRe = try? NSRegularExpression(pattern: "<row[^>]*>(.*?)</row>", options: [.dotMatchesLineSeparators]),
              let cellRe = try? NSRegularExpression(pattern: "<c\\b([^>]*)>(.*?)</c>", options: [.dotMatchesLineSeparators]) else { return "" }
        for rm in rowRe.matches(in: xml, range: NSRange(location: 0, length: ns.length)) where rm.numberOfRanges > 1 {
            let rowXML = ns.substring(with: rm.range(at: 1))
            let rns = rowXML as NSString
            var cells: [String] = []
            for cm in cellRe.matches(in: rowXML, range: NSRange(location: 0, length: rns.length)) where cm.numberOfRanges > 2 {
                let attrs = rns.substring(with: cm.range(at: 1))
                let inner = rns.substring(with: cm.range(at: 2))
                if attrs.contains("t=\"s\"") {
                    let v = value(inner)
                    if let idx = Int(v), idx >= 0, idx < shared.count { cells.append(shared[idx]) } else { cells.append(v) }
                } else if attrs.contains("t=\"inlineStr\"") || attrs.contains("t=\"str\"") {
                    let runs = textRuns(inner)
                    cells.append(runs.isEmpty ? value(inner) : runs.joined())
                } else {
                    cells.append(value(inner))
                }
            }
            let line = cells.joined(separator: "\t").trimmingCharacters(in: .whitespaces)
            if !line.isEmpty { lines.append(line) }
        }
        return lines.joined(separator: "\n")
    }

    static func value(_ xml: String) -> String {
        let ns = xml as NSString
        if let re = try? NSRegularExpression(pattern: "<v>([^<]*)</v>"),
           let m = re.firstMatch(in: xml, range: NSRange(location: 0, length: ns.length)), m.numberOfRanges > 1 {
            return unescape(ns.substring(with: m.range(at: 1)))
        }
        return ""
    }

    static func unescape(_ s: String) -> String {
        var r = s
        for (a, b) in [("&lt;", "<"), ("&gt;", ">"), ("&quot;", "\""), ("&apos;", "'"), ("&#10;", "\n"), ("&#9;", "\t"), ("&amp;", "&")] {
            r = r.replacingOccurrences(of: a, with: b)
        }
        return r
    }
}

struct AttachmentChip: View {
    let attachment: Attachment
    var onRemove: (() -> Void)? = nil
    @State private var showPlayer = false

    private var shareURL: URL? {
        guard attachment.kind == "genfile", let d = attachment.fileData else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(attachment.name)
        try? d.write(to: url)
        return url
    }

    var body: some View {
        if let url = shareURL {
            ShareLink(item: url) { chipContent }
                .buttonStyle(.plain)
        } else {
            chipContent
        }
    }

    private var chipContent: some View {
        HStack(spacing: 6) {
            if attachment.kind == "video", let f = attachment.frames?.first, let ui = UIImage(data: f) {
                Image(uiImage: ui)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 36, height: 36)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(Image(systemName: "play.fill").font(.caption2).foregroundColor(.white))
            } else {
                Image(systemName: "doc.text.fill")
                    .font(.title3)
                    .foregroundColor(.accentColor)
                    .frame(width: 36, height: 36)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(attachment.name).font(.caption).lineLimit(1)
                Text(attachment.kind == "video" ? "视频 · \(attachment.frames?.count ?? 0) 张画面"
                     : attachment.kind == "genfile" ? "点卡片分享或保存 · \(max(1, (attachment.fileData?.count ?? 0) / 1024)) KB"
                                                 : "\(attachment.note ?? "文件") · \(attachment.text?.count ?? 0) 字")
                    .font(.caption2).foregroundColor(.secondary).lineLimit(1)
            }
            if let remove = onRemove {
                Button { remove() } label: {
                    Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                }
                .buttonStyle(.borderless)
            }
        }
        .padding(6)
        .frame(maxWidth: 240, alignment: .leading)
        .glassSurface(cornerRadius: 14)
        .contentShape(RoundedRectangle(cornerRadius: 14))
        .onTapGesture {
            if attachment.videoFile != nil { showPlayer = true }
        }
        .sheet(isPresented: $showPlayer) {
            if let f = attachment.videoFile {
                VideoPlayer(player: AVPlayer(url: VideoFiles.url(f)))
                    .ignoresSafeArea()
                    .onDisappear { showPlayer = false }
            }
        }
    }
}

func estimateTokens(_ s: String) -> Int {
    if s.isEmpty { return 0 }
    var cjk = 0
    var other = 0
    for ch in s {
        if ch.unicodeScalars.contains(where: { $0.value >= 0x2E80 }) { cjk += 1 } else { other += 1 }
    }
    return cjk + other / 4
}

// MARK: - Helpers

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

extension UIImage {
    func downscaled(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide, longest > 0 else { return self }
        let scale = maxSide / longest
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: newSize, format: format).image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - 朗读 / 语音输入

/// 朗读助手回复（中文语音），同一时间只读一条
@MainActor
final class SpeechSpeaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = SpeechSpeaker()
    @Published var speakingMessageID: UUID?
    private let synth = AVSpeechSynthesizer()

    override init() {
        super.init()
        synth.delegate = self
    }

    func toggle(messageID: UUID, text: String) {
        if speakingMessageID == messageID {
            stop()
            return
        }
        synth.stopSpeaking(at: .immediate)
        // 去掉 Markdown 符号，读出来顺耳一点
        let clean = text
            .replacingOccurrences(of: "#", with: "")
            .replacingOccurrences(of: "*", with: "")
            .replacingOccurrences(of: "`", with: "")
            .trimmed
        guard !clean.isEmpty else { return }
        let u = AVSpeechUtterance(string: clean)
        u.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        u.rate = AVSpeechUtteranceDefaultSpeechRate
        speakingMessageID = messageID
        synth.speak(u)
    }

    func stop() {
        synth.stopSpeaking(at: .immediate)
        speakingMessageID = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in self.speakingMessageID = nil }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer,
                                       didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.speakingMessageID = nil }
    }
}

/// 语音转文字填进输入框（中文识别）
@MainActor
final class VoiceInput: ObservableObject {
    @Published var isRecording = false
    @Published var errorText: String?
    @Published var transcript = ""
    private var starting = false
    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?

    func toggle() {
        if isRecording { stop() } else { start() }
    }

    private func start() {
        guard !isRecording, !starting else { return }
        starting = true
        errorText = nil
        guard let recognizer, recognizer.isAvailable else {
            starting = false
            errorText = "这台手机现在用不了语音识别，检查一下网络或稍后再试。"
            return
        }
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                guard let self else { return }
                guard status == .authorized else {
                    self.starting = false
                    self.errorText = "没给语音识别权限。去「设置 → 极简AI」里把语音识别打开，再回来试。"
                    return
                }
                self.requestMic { ok in
                    if ok { self.begin(recognizer) }
                    else {
                        self.starting = false
                        self.errorText = "没给麦克风权限。去「设置 → 极简AI」里把麦克风打开，再回来试。"
                    }
                }
            }
        }
    }

    private func requestMic(_ done: @escaping (Bool) -> Void) {
        if #available(iOS 17.0, *) {
            AVAudioApplication.requestRecordPermission { ok in
                DispatchQueue.main.async { done(ok) }
            }
        } else {
            AVAudioSession.sharedInstance().requestRecordPermission { ok in
                DispatchQueue.main.async { done(ok) }
            }
        }
    }

    private func begin(_ recognizer: SFSpeechRecognizer) {
        transcript = ""
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            let req = SFSpeechAudioBufferRecognitionRequest()
            req.shouldReportPartialResults = true
            request = req
            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.request?.append(buffer)
            }
            engine.prepare()
            try engine.start()
            starting = false
            isRecording = true
            task = recognizer.recognitionTask(with: req) { [weak self] result, error in
                DispatchQueue.main.async {
                    guard let self else { return }
                    if let result {
                        self.transcript = result.bestTranscription.formattedString
                        if result.isFinal { self.stop() }
                    }
                    if error != nil { self.stop() }
                }
            }
        } catch {
            errorText = "语音输入没启动起来：\(error.localizedDescription)"
            stop()
        }
    }

    func stop() {
        starting = false
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request?.endAudio()
        task?.cancel()
        request = nil
        task = nil
        isRecording = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

// MARK: - Conversation list

struct ContentView: View {
    @EnvironmentObject var store: ChatStore
    @EnvironmentObject var settings: AppSettings
    @State private var path: [UUID] = []
    @State private var showSettings = false
    @State private var renaming: Conversation?
    @State private var renameText = ""

    var body: some View {
        NavigationStack(path: $path) {
            List {
                ForEach(store.conversations) { c in
                    NavigationLink(value: c.id) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(c.title).lineLimit(1)
                            Text(c.messages.last?.content.isEmpty == false ? c.messages.last!.content : "空对话")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                        .padding(.vertical, 2)
                    }
                    .contextMenu {
                        Button { renaming = c; renameText = c.title } label: {
                            Label("修改名称", systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            if let i = store.conversations.firstIndex(where: { $0.id == c.id }) {
                                store.delete(at: IndexSet(integer: i))
                            }
                        } label: { Label("删除", systemImage: "trash") }
                    }
                }
                .listRowBackground(Color.clear)
            }
            .scrollContentBackground(.hidden)
            .background { AppBackdrop() }
            .simultaneousGesture(
                DragGesture(minimumDistance: 60)
                    .onEnded { v in
                        guard abs(v.translation.width) > 90,
                              abs(v.translation.width) > abs(v.translation.height) * 1.5 else { return }
                        if v.translation.width > 0 {
                            showSettings = true
                        }
                    }
            )
            .overlay {
                if store.conversations.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "bubble.left.and.bubble.right")
                            .font(.system(size: 44))
                            .foregroundColor(.secondary)
                        Text(settings.isReady ? "点右上角开始新对话" : "先点左上角齿轮，填上你的 sk")
                            .foregroundColor(.secondary)
                    }
                }
            }
            .navigationTitle("极简AI")
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button { showSettings = true } label: { Image(systemName: "gearshape") }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { newChat() } label: { Image(systemName: "square.and.pencil") }
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ChatView(conversationID: id)
            }
            .sheet(isPresented: $showSettings) {
                SettingsView(onClearAll: { store.deleteAll() })
            }
            .onAppear {
                if !settings.isReady { showSettings = true }
            }
            .alert("修改名称", isPresented: Binding(get: { renaming != nil },
                                                  set: { if !$0 { renaming = nil } })) {
                TextField("对话名称", text: $renameText)
                Button("取消", role: .cancel) { renaming = nil }
                Button("保存") {
                    if let c = renaming { store.rename(c.id, to: renameText) }
                    renaming = nil
                }
            }
        }
    }

    private func newChat() {
        let c = store.newConversation()
        path.append(c.id)
    }
}

// MARK: - Chat

@MainActor
struct ChatView: View {
    let conversationID: UUID
    @EnvironmentObject var store: ChatStore
    @EnvironmentObject var settings: AppSettings
    @State private var input = ""
    @State private var images: [Data] = []
    @State private var pickerItems: [PhotosPickerItem] = []
    @State private var pendingAttachments: [Attachment] = []
    @State private var showPhotoPicker = false
    @State private var showFileImporter = false
    @State private var loadingAttachments = false
    @State private var attachError: String?
    @State private var lastAutoScroll = Date.distantPast
    private var streamTask: Task<Void, Never>? {
        get { store.streamingConversationID == conversationID ? store.streamTask : nil }
        nonmutating set {
            store.streamTask = newValue
            store.streamingConversationID = newValue == nil ? nil : conversationID
        }
    }
    @State private var errorText: String?
    @State private var showSettings = false
    @State private var lastUsage: (prompt: Int, completion: Int)?
    @State private var lastFinish: String?
    @State private var videoSize = "720x1280"
    @State private var videoSeconds = 10
    @FocusState private var inputFocused: Bool
    @State private var focusLostAt: Date?
    @State private var showPlusDialog = false
    @ObservedObject private var speaker = SpeechSpeaker.shared
    @StateObject private var voice = VoiceInput()
    @State private var voiceBaseText = ""

    private var displayTitle: String {
        let t = conversation?.title ?? "对话"
        return t.hasPrefix("http") ? "链接分析" : t
    }

    private var conversation: Conversation? {
        store.conversations.first { $0.id == conversationID }
    }

    var body: some View {
        chatArea
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            inputBar
        }
        .background { AppBackdrop() }
        .toolbarBackground(.ultraThinMaterial, for: .navigationBar)
        .navigationTitle(displayTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Menu {
                    ForEach(settings.providers) { p in
                        Button {
                            settings.activeID = p.id
                            lastUsage = nil
                        } label: {
                            Label("\(p.name) · \(p.model.isEmpty ? "未选模型" : p.model)",
                                  systemImage: p.id == settings.activeID ? "checkmark.circle.fill" : "circle")
                        }
                    }
                    Divider()
                    Button { showSettings = true } label: { Label("管理服务商", systemImage: "gearshape") }
                } label: {
                    HStack(spacing: 2) {
                        Text(settings.active.name).font(.subheadline)
                        Image(systemName: "chevron.down").font(.caption2)
                    }
                }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView(onClearAll: nil) }
        .onChange(of: pickerItems) { items in
            Task { await loadPicked(items) }
        }
        .onChange(of: voice.transcript) { t in
            if voice.isRecording || !t.isEmpty {
                input = voiceBaseText + t
            }
        }
        .onDisappear {
            voice.stop()
            speaker.stop()
        }
    }

    // 拆出来单独算，body 太长编译器类型检查会超时
    private var chatArea: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if (conversation?.messages ?? []).isEmpty {
                            VStack(spacing: 14) {
                                VStack(spacing: 8) {
                                    Text("有什么想问的？").font(.title3.weight(.semibold))
                                    Text("\(settings.active.name) · \(settings.model.isEmpty ? "未设置模型" : settings.model)")
                                        .font(.footnote).foregroundColor(.secondary)
                                    if let pn = conversation?.presetName {
                                        Text("已选助手：\(pn)，直接发消息就行")
                                            .font(.footnote).foregroundColor(.accentColor)
                                    }
                                }
                                // 助手预设：点一个，这个对话就按那个角色聊（再点一次取消）
                                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                                    ForEach(settings.allPresets) { preset in
                                        Button {
                                            store.setPreset(conversationID, preset: preset)
                                        } label: {
                                            HStack(spacing: 6) {
                                                Image(systemName: conversation?.presetName == preset.name
                                                      ? "checkmark.circle.fill" : "person.crop.circle")
                                                Text(preset.name).lineLimit(1)
                                                Spacer()
                                            }
                                            .font(.subheadline)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 10)
                                            .glassSurface(cornerRadius: 14,
                                                          tint: conversation?.presetName == preset.name
                                                              ? Color.blue.opacity(0.35) : nil)
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .frame(maxWidth: 420)
                            }
                            .frame(maxWidth: .infinity)
                            .modifier(CenteredEmptyState())
                            .transition(.opacity.combined(with: .scale(scale: 0.96)))
                        }
                        let msgs = conversation?.messages ?? []
                        ForEach(msgs) { m in
                            MessageRow(
                                message: m,
                                isStreaming: streamTask != nil && m.id == msgs.last?.id,
                                onRegenerate: regenAction(for: m, last: msgs.last?.id),
                                onContinue: continueAction(for: m, last: msgs.last?.id),
                                onDelete: { deleteMessage(m.id) },
                                isSpeaking: speaker.speakingMessageID == m.id
                            )
                            .equatable()
                            .id(m.id)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                        }
                        if let e = errorText {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("出错了", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundColor(.red)
                                Text(e).font(.footnote).textSelection(.enabled)
                                Button("重试") { errorText = nil; retryLast() }
                                    .buttonStyle(.bordered)
                            }
                            .padding(12)
                            .glassSurface(cornerRadius: 16, tint: Color.red.opacity(0.25))
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .simultaneousGesture(
                    TapGesture().onEnded {
                        if inputFocused { inputFocused = false }
                    }
                )
                .onChange(of: conversation?.messages.last?.content) { _ in
                    // 流式出字时别每 50 毫秒都滚一次，页面会卡；半秒滚一次够了
                    if Date().timeIntervalSince(lastAutoScroll) > 0.5 {
                        lastAutoScroll = Date()
                        proxy.scrollTo("bottom", anchor: .bottom)
                    }
                }
                .onChange(of: conversation?.messages.count) { _ in
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
                .onAppear {
                    // 打开旧对话直接停在最新消息：等布局算完多滚几次
                    for delay in [0.0, 0.15, 0.4, 0.8] {
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                            proxy.scrollTo("bottom", anchor: .bottom)
                        }
                    }
                }
                .onReceive(NotificationCenter.default.publisher(
                    for: UIApplication.userDidTakeScreenshotNotification)) { _ in
                    // 截图会让系统收起键盘：先主动失焦，截完再重新聚焦把键盘叫回来
                    let justLost = focusLostAt.map { Date().timeIntervalSince($0) < 2 } ?? false
                    if inputFocused || justLost {
                        inputFocused = false
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
                            inputFocused = true
                        }
                    }
                }
                .onReceive(NotificationCenter.default.publisher(
                    for: UIApplication.didBecomeActiveNotification)) { _ in
                    let justLost = focusLostAt.map { Date().timeIntervalSince($0) < 3 } ?? false
                    if justLost && !inputFocused {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                            inputFocused = true
                        }
                    }
                }
                .onChange(of: inputFocused) { focused in
                    if !focused { focusLostAt = Date() }
                    if focused {
                        // 键盘弹起后把最后一条消息滚到输入框上方，不被键盘挡住
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                            withAnimation(.easeOut(duration: 0.25)) {
                                proxy.scrollTo("bottom", anchor: .bottom)
                            }
                        }
                    }
                }
            }
        }
    }

    private var usageText: String {
        let est = estimatedTokens
        if let u = lastUsage, u.prompt > 0 {
            return "上次：输入 \(u.prompt) + 输出 \(u.completion) token · 本对话约 \(max(est, u.prompt)) token"
        }
        return est > 0 ? "本对话约 \(est) token（估算）" : ""
    }

    private var estimatedTokens: Int {
        var total = estimateTokens(settings.systemPrompt)
        for m in conversation?.messages ?? [] {
            total += estimateTokens(m.role == "user" ? m.fullText : m.content) + 4 + m.allImages.count * 800
        }
        return total
    }

    private var hasContent: Bool {
        !input.trimmed.isEmpty || !images.isEmpty || !pendingAttachments.isEmpty
    }

    private var plusMenu: some View {
        Menu {
            Button { showPhotoPicker = true } label: {
                Label("照片或视频", systemImage: "photo.on.rectangle")
            }
            Button { showFileImporter = true } label: {
                Label("文件", systemImage: "doc")
            }
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 17, weight: .semibold))
                .frame(width: 38, height: 38)
                .glassSurface(cornerRadius: 19)
        }
    }

    private var inputBar: some View {
        VStack(spacing: 6) {
            if loadingAttachments {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("正在读取…").font(.caption).foregroundColor(.secondary)
                }
            }
            if let e = attachError {
                Text(e).font(.caption).foregroundColor(.red)
                    .padding(.horizontal, 10)
                    .onTapGesture { attachError = nil }
            }
            if let e = voice.errorText {
                Text(e).font(.caption).foregroundColor(.red)
                    .padding(.horizontal, 10)
                    .onTapGesture { voice.errorText = nil }
            }
            if voice.isRecording {
                HStack(spacing: 8) {
                    Image(systemName: "mic.fill").foregroundColor(.red)
                    Text("正在听…说完点一下麦克风停止").font(.caption).foregroundColor(.secondary)
                }
            }
            if !pendingAttachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(pendingAttachments) { a in
                            AttachmentChip(attachment: a) {
                                pendingAttachments.removeAll { $0.id == a.id }
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                }
            }
            if !images.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(Array(images.enumerated()), id: \.offset) { i, d in
                            ZStack(alignment: .topTrailing) {
                                if let ui = UIImage(data: d) {
                                    Image(uiImage: ui)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                }
                                Button {
                                    if i < images.count { images.remove(at: i) }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.white)
                                        .background(Circle().fill(Color.black.opacity(0.5)))
                                }
                                .padding(2)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                }
            }
            HStack(alignment: .bottom, spacing: 8) {
                TextField("发消息…", text: $input, axis: .vertical)
                    .focused($inputFocused)
                    .lineLimit(1...6)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .glassSurface(cornerRadius: 22)
                    .overlay(RoundedRectangle(cornerRadius: 22)
                        .stroke(Color.blue.opacity(inputFocused ? 0.45 : 0), lineWidth: 1.2))
                    .animation(.easeInOut(duration: 0.2), value: inputFocused)
                Button {
                    if voice.isRecording {
                        voice.stop()
                    } else {
                        voiceBaseText = input
                        voice.toggle()
                    }
                } label: {
                    Image(systemName: voice.isRecording ? "mic.fill" : "mic")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundColor(voice.isRecording ? .red : .primary)
                        .frame(width: 38, height: 38)
                        .glassSurface(cornerRadius: 19)
                }
                .buttonStyle(.plain)
                .padding(.bottom, 2)
                Button {
                    if streamTask != nil { streamTask?.cancel() }
                    else if hasContent { send() }
                    else { showPlusDialog = true }
                } label: {
                    Image(systemName: streamTask != nil ? "stop.fill"
                          : (hasContent ? "arrow.up" : "plus"))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(hasContent && streamTask == nil
                                         ? Color.white : Color.primary)
                        .frame(width: 38, height: 38)
                        .background {
                            Circle().fill(LinearGradient(
                                colors: [.blue, .purple],
                                startPoint: .topLeading, endPoint: .bottomTrailing))
                                .opacity(hasContent && streamTask == nil ? 1 : 0)
                        }
                        .glassSurface(cornerRadius: 19)
                        .symbolReplaceTransition()
                }
                .buttonStyle(.plain)
                .disabled(loadingAttachments && hasContent)
                .padding(.bottom, 2)
                .animation(.snappy(duration: 0.28), value: hasContent)
                .animation(.snappy(duration: 0.28), value: streamTask != nil)
                .confirmationDialog("添加", isPresented: $showPlusDialog,
                                    titleVisibility: .hidden) {
                    Button("照片或视频") { showPhotoPicker = true }
                    Button("文件") { showFileImporter = true }
                    Button("取消", role: .cancel) {}
                }
            }
            .padding(.horizontal, 10)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: hasContent)
            .animation(.spring(response: 0.32, dampingFraction: 0.82), value: streamTask != nil)
            .photosPicker(isPresented: $showPhotoPicker, selection: $pickerItems,
                          maxSelectionCount: 6, matching: .any(of: [.images, .videos]))
        }
        .padding(.vertical, 8)
        .fileImporter(isPresented: $showFileImporter, allowedContentTypes: [.item],
                      allowsMultipleSelection: true) { result in
            switch result {
            case .success(let urls): Task { await loadFiles(urls) }
            case .failure(let e): attachError = e.localizedDescription
            }
        }
    }

    private func loadPicked(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        loadingAttachments = true
        attachError = nil
        var failed = 0
        for it in items {
            let isVideo = it.supportedContentTypes.contains { $0.conforms(to: .movie) || $0.conforms(to: .audiovisualContent) }
            if isVideo {
                do {
                    guard let v = try await it.loadTransferable(type: VideoTransfer.self) else { failed += 1; continue }
                    defer { try? FileManager.default.removeItem(at: v.url) }
                    let a = try await AttachmentLoader.video(at: v.url, name: "视频.\(v.url.pathExtension)")
                    pendingAttachments.append(a)
                } catch {
                    failed += 1
                    attachError = error.localizedDescription
                }
            } else if let d = try? await it.loadTransferable(type: Data.self),
                      let j = AttachmentLoader.image(from: d) {
                images.append(j)
            } else {
                failed += 1
            }
        }
        if failed > 0 && attachError == nil { attachError = "有 \(failed) 个没读出来" }
        pickerItems = []
        loadingAttachments = false
    }

    private func loadFiles(_ urls: [URL]) async {
        guard !urls.isEmpty else { return }
        loadingAttachments = true
        attachError = nil
        var errors: [String] = []
        for u in urls {
            do {
                switch try await AttachmentLoader.load(url: u) {
                case .image(let d): images.append(d)
                case .attachment(let a): pendingAttachments.append(a)
                }
            } catch {
                errors.append(error.localizedDescription)
            }
        }
        if !errors.isEmpty { attachError = errors.joined(separator: "\n") }
        loadingAttachments = false
    }

    /// 文字里说了要生成视频，就直接按这段文字当提示词生视频，不用单独入口
    private func videoPrompt(from text: String) -> String? {
        let t = text.trimmed
        guard !t.isEmpty else { return nil }
        let patterns = [#"(生成|生|做|制作|拍|来|搞)(一个|一段|个|段|条)?[^，。,.]{0,6}视频"#,
                        #"视频(生成|制作)"#,
                        #"(?i)(generate|make|create)\s+(a\s+)?video"#]
        for pat in patterns {
            if let r = t.range(of: pat, options: .regularExpression) {
                var prompt = String(t[r.upperBound...])
                    .trimmingCharacters(in: CharacterSet(charactersIn: " ：:，,。"))
                if prompt.count < 4 { prompt = t }
                return prompt
            }
        }
        return nil
    }

    /// 文字里说了要生成图片，就直接按这段文字当提示词生图
    private func imagePrompt(from text: String) -> String? {
        let t = text.trimmed
        guard !t.isEmpty else { return nil }
        let patterns = [#"(给我|发给我|我要|想要|发|来|搞|弄)(一|一个|一张|一幅|个|张)[^，。,.]{0,12}?(图片|照片|插画|海报|头像|壁纸|表情包|图)"#,
                        #"(生成|生|做|制作|画|来|搞)(一|一个|一张|幅|个|张)?[^，。,.]{0,6}(图片|图|照片|插画|海报|头像|壁纸|表情包)"#,
                        #"画(一|一个|一只|一张|幅)"#,
                        #"(生成|生|做|来)(一个|一只|一头|一条|一匹)"#,
                        #"(?i)(generate|make|create|draw)\s+(an?\s+)?(image|picture|photo)"#]
        for pat in patterns {
            if let r = t.range(of: pat, options: .regularExpression) {
                var prompt = String(t[r.upperBound...])
                    .trimmingCharacters(in: CharacterSet(charactersIn: " ：:，,。"))
                if prompt.count < 2 { prompt = t }
                return prompt
            }
        }
        return nil
    }

    private func send() {
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        voice.stop()
        let text = input.trimmed
        // 「记住：…」开头：先存进长期记忆，再正常发出去让模型回复
        if text.hasPrefix("记住") {
            let rest = String(text.dropFirst(2))
                .trimmingCharacters(in: CharacterSet(charactersIn: "：:，, "))
            if !rest.isEmpty { settings.addMemory(rest) }
        }
        if let prompt = videoPrompt(from: text) {
            guard !settings.key(for: settings.videoProvider).trimmed.isEmpty else { showSettings = true; return }
            if text.contains("横屏") { videoSize = "1280x720" }
            else if text.contains("方形") || text.contains("正方形") { videoSize = "1024x1024" }
            else if text.contains("竖屏") { videoSize = "720x1280" }
            if let m = text.range(of: #"(\d{1,2})\s*秒"#, options: .regularExpression),
               let n = Int(text[m].filter { $0.isNumber }), (3...30).contains(n) {
                videoSeconds = n
            }
            sendVideo(prompt: prompt)
            return
        }
        if let prompt = imagePrompt(from: text) {
            guard !settings.key(for: settings.imageProvider).trimmed.isEmpty else { showSettings = true; return }
            let size = text.contains("横屏") || text.contains("横版") ? "1536x1024"
                : (text.contains("竖屏") || text.contains("竖版") ? "1024x1536" : "1024x1024")
            sendImage(prompt: prompt, size: size)
            return
        }
        if let kind = FileGen.kind(from: text) {
            guard settings.isReady else { showSettings = true; return }
            sendFile(kind: kind, request: text)
            return
        }
        guard !text.isEmpty || !images.isEmpty || !pendingAttachments.isEmpty else { return }
        guard settings.isReady else { showSettings = true; return }
        guard let idx = store.index(of: conversationID) else { return }
        errorText = nil
        let msg = ChatMessage(role: "user", content: text,
                              images: images.isEmpty ? nil : images,
                              attachments: pendingAttachments.isEmpty ? nil : pendingAttachments)
        store.conversations[idx].messages.append(msg)
        if store.conversations[idx].title == "新对话" {
            store.conversations[idx].title = !text.isEmpty ? String(text.prefix(20))
                : (pendingAttachments.first?.name ?? "图片对话")
        }
        input = ""
        images = []
        pendingAttachments = []
        attachError = nil
        generate()
    }

   
/// 打字说「给我一个 Excel / 生成 Word 文档」，App 让模型出内容、自己打包成真文件
private func sendFile(kind: String, request: String) {
guard streamTask == nil, let idx = store.index(of: conversationID) else { return}
errorText = nil
attachError = nil
let userMsg = ChatMessage(role: "user", content: request,
images: images.isEmpty ? nil : images,
attachments: pendingAttachments.isEmpty ? nil : pendingAttachments)
store.conversations[idx].messages.append(userMsg)
if store.conversations[idx].title == "新对话" {
store.conversations[idx].title = String(request.prefix(20))
}
input = ""
images = []
pendingAttachments = []
let reply = ChatMessage(role: "assistant", content: "正在给你做文件…")
let replyID = reply.id
store.conversations[idx].messages.append(reply)
store.save()

var history: [[String: Any]] = []
let sys = settings.systemPrompt.trimmed
if !sys.isEmpty {
history.append(["role": "system",
"content": "【用户设定的最高优先级指令，每次回复都必须遵守】\n\(sys)"])
}
if let pp = store.conversations[idx].presetPrompt?.trimmed, !pp.isEmpty {
history.append(["role": "system", "content": "【本对话的助手预设】\n\(pp)"])
}
let mem = settings.memoryPrompt
if !mem.isEmpty {
history.append(["role": "system", "content": mem])
}
for m in store.conversations[idx].messages.dropLast()
where !(m.role == "assistant" && m.content.isEmpty) && m.videoFile == nil {
history.append(m.apiPayload)
}
history.append(["role": "user", "content": FileGen.instruction(kind: kind)])
let title = store.conversations[idx].title
let client = APIClient(baseURL: settings.baseURL, apiKey: settings.apiKey, customHeaders: settings.active.customHeaders ?? "")
let model = settings.model.trimmed

streamTask = Task {
var out = ""
do {
for try await ev in client.stream(model: model, messages: history, temperature: nil,
reasoningEffort: "auto") {
if case .content(let t) = ev { out += t}
}
if let f = FileGen.build(kind: kind, title: title, modelText: out) {
updateMessage(replyID) { m in
m.attachments = [Attachment(name: f.name, kind: "genfile", fileData: f.data)]
m.content = "文件做好了，点下面的文件卡片就能分享或存到「文件」里。"
}
} else {
updateMessage(replyID) { $0.content = "文件没做出来，模型返回的内容不对劲，再让我试一次。"}
}
} catch is CancellationError {
updateMessage(replyID) { $0.content = "已停止。"}
} catch let e as URLError where e.code == .cancelled {
updateMessage(replyID) { $0.content = "已停止。"}
} catch {
errorText = friendlyError(error)
updateMessage(replyID) { $0.content = "文件没做出来，看上面的错误提示。"}
}
store.save()
streamTask = nil
}
}

 private func sendImage(prompt: String, size: String) {
        guard streamTask == nil, let idx = store.index(of: conversationID) else { return }
        errorText = nil
        attachError = nil
        let userMsg = ChatMessage(role: "user", content: "🎨 生成图片：\(prompt)",
                                  images: images.isEmpty ? nil : images)
        store.conversations[idx].messages.append(userMsg)
        if store.conversations[idx].title == "新对话" {
            store.conversations[idx].title = String(prompt.prefix(20))
        }
        input = ""
        images = []
        pendingAttachments = []
        let reply = ChatMessage(role: "assistant", content: "正在生成图片…一般要几十秒，别关 App。")
        let replyID = reply.id
        store.conversations[idx].messages.append(reply)
        store.save()

        var ip = settings.imageProvider
        var client = APIClient(baseURL: ip.baseURL, apiKey: settings.key(for: ip), customHeaders: ip.customHeaders ?? "")
        let rawChosen = (ip.imageModel ?? "").trimmed
        let chosen = ImageModelPicker.keywords.contains { rawChosen.lowercased().contains($0) } ? rawChosen : ""

        streamTask = Task {
            do {
                var model = chosen
                if model.isEmpty {
                    updateMessage(replyID) { $0.content = "正在自动识别「\(ip.name)」这套 sk 里能生图的模型…" }
                    let list = (try? await client.listModels()) ?? []
                    if let found = ImageModelPicker.pick(from: list) {
                        model = found
                        settings.setImageModel(found, for: ip)
                        updateMessage(replyID) { $0.content = "识别到生图模型 \(found)，正在生成…一般要几十秒，别关 App。" }
                    } else {
                        var foundAny = false
                        for other in settings.providers where other.id != ip.id && !settings.key(for: other).trimmed.isEmpty {
                            let c2 = APIClient(baseURL: other.baseURL, apiKey: settings.key(for: other), customHeaders: other.customHeaders ?? "")
                            let list2 = (try? await c2.listModels()) ?? []
                            if let found = ImageModelPicker.pick(from: list2) {
                                ip = other
                                client = c2
                                model = found
                                settings.imageProviderID = other.id
                                settings.setImageModel(found, for: other)
                                updateMessage(replyID) { $0.content = "在「\(other.name)」里识别到生图模型 \(found)，正在生成…一般要几十秒，别关 App。" }
                                foundAny = true
                                break
                            }
                        }
                        if !foundAny {
                            updateMessage(replyID) { $0.content = "这几套 sk 都生不了图，我换免费图源给你弄一张…" }
                            if let data = await FreeImage.fetch(prompt: prompt, size: size) {
                                updateMessage(replyID) { m in
                                    m.images = [data]
                                    m.content = "给你弄来了，长按图片可以保存到相册。"
                                }
                            } else {
                                updateMessage(replyID) { $0.content = "图片没弄来，可能是网络问题，等会儿再让我试一次。" }
                            }
                            store.save()
                            streamTask = nil
                            return
                        }
                    }
                }
                let data = try await client.generateImage(model: model, prompt: prompt, size: size)
                updateMessage(replyID) { m in
                    m.images = [data]
                    m.content = "图片生成好了，长按图片可以保存到相册。"
                }
            } catch is CancellationError {
                updateMessage(replyID) { $0.content = "已停止等待。" }
            } catch let e as URLError where e.code == .cancelled {
                updateMessage(replyID) { $0.content = "已停止等待。" }
            } catch {
                updateMessage(replyID) { $0.content = "这套 sk 生图失败了，我换免费图源给你弄一张…" }
                if let data = await FreeImage.fetch(prompt: prompt, size: size) {
                    updateMessage(replyID) { m in
                        m.images = [data]
                        m.content = "给你弄来了，长按图片可以保存到相册。"
                    }
                } else {
                    errorText = friendlyError(error)
                    updateMessage(replyID) { $0.content = "图片没弄来，看上面的错误提示。" }
                }
            }
            store.save()
            streamTask = nil
        }
    }

    private func sendVideo(prompt: String) {
        guard streamTask == nil, let idx = store.index(of: conversationID) else { return }
        errorText = nil
        attachError = nil
        let firstFrame = images.first
        let userMsg = ChatMessage(role: "user", content: "🎬 生成视频：\(prompt)",
                                  images: images.isEmpty ? nil : images)
        store.conversations[idx].messages.append(userMsg)
        if store.conversations[idx].title == "新对话" {
            store.conversations[idx].title = String(prompt.prefix(20))
        }
        input = ""
        images = []
        pendingAttachments = []
        let reply = ChatMessage(role: "assistant", content: "已提交，正在生成视频…一般要 1～5 分钟，别关 App。")
        let replyID = reply.id
        store.conversations[idx].messages.append(reply)
        store.save()

        var vp = settings.videoProvider
        var client = APIClient(baseURL: vp.baseURL,
                               apiKey: settings.key(for: vp),
                               customHeaders: vp.customHeaders ?? "")
        let rawChosen = (vp.videoModel ?? "").trimmed
        let chosen = VideoModelPicker.keywords.contains { rawChosen.lowercased().contains($0) } ? rawChosen : ""
        let chatModel = vp.model.trimmed
        let size = videoSize
        let seconds = videoSeconds

        streamTask = Task {
            do {
                var model = chosen
                if model.isEmpty {
                    updateMessage(replyID) { $0.content = "正在自动识别「\(vp.name)」这套 sk 里能生视频的模型…" }
                    let list = (try? await client.listModels()) ?? []
                    if let found = VideoModelPicker.pick(from: list) {
                        model = found
                        settings.setVideoModel(found, for: vp)
                        updateMessage(replyID) { $0.content = "识别到生视频模型 \(found)，正在生成…一般要 1～5 分钟，别关 App。" }
                    } else {
                        var foundAny = false
                        for other in settings.providers where other.id != vp.id && !settings.key(for: other).trimmed.isEmpty {
                            let c2 = APIClient(baseURL: other.baseURL, apiKey: settings.key(for: other), customHeaders: other.customHeaders ?? "")
                            let list2 = (try? await c2.listModels()) ?? []
                            if let found = VideoModelPicker.pick(from: list2) {
                                vp = other
                                client = c2
                                model = found
                                settings.videoProviderID = other.id
                                settings.setVideoModel(found, for: other)
                                updateMessage(replyID) { $0.content = "在「\(other.name)」里识别到生视频模型 \(found)，正在生成…一般要 1～5 分钟，别关 App。" }
                                foundAny = true
                                break
                            }
                        }
                        if !foundAny {
                            updateMessage(replyID) { $0.content = "没有可用的视频模型" }
                            store.save()
                            streamTask = nil
                            return
                        }
                    }
                }
                var job = try await client.createVideo(model: model, prompt: prompt, size: size,
                                                       seconds: seconds, image: firstFrame)
                let started = Date()
                while true {
                    try Task.checkCancellation()
                    let st = job.status
                    if job.url != nil || ["completed", "succeeded", "success", "done", "finished"].contains(st) {
                        break
                    }
                    if ["failed", "error", "cancelled", "canceled"].contains(st) {
                        throw APIError(message: "视频生成失败（状态：\(st)）。可能是模型名不对、余额不足，或者这个模型不支持这个尺寸/时长。")
                    }
                    let waited = Int(Date().timeIntervalSince(started))
                    if waited > 900 {
                        throw APIError(message: "等了 15 分钟还没好，任务可能卡住了。任务号 \(job.id)，稍后再试。")
                    }
                    let pct = job.progress.map { " \($0)%" } ?? ""
                    updateMessage(replyID) { $0.content = "正在生成视频…\(pct) 已等 \(waited) 秒，别关 App。" }
                    try await Task.sleep(nanoseconds: 5_000_000_000)
                    guard !job.id.isEmpty else { throw APIError(message: "接口没返回任务号，没法查进度") }
                    job = try await client.videoStatus(id: job.id)
                }
                updateMessage(replyID) { $0.content = "生成好了，正在下载…" }
                let data = try await client.downloadVideo(job: job)
                let name = try VideoFiles.save(data)
                updateMessage(replyID) { m in
                    m.videoFile = name
                    m.content = "视频生成好了（\(data.count / 1024) KB）"
                }
            } catch is CancellationError {
                updateMessage(replyID) { $0.content = "已停止等待。任务可能还在服务器上跑，但这边拿不到结果了。" }
            } catch let e as URLError where e.code == .cancelled {
                updateMessage(replyID) { $0.content = "已停止等待。" }
            } catch {
                errorText = friendlyError(error)
                updateMessage(replyID) { $0.content = "视频没生成出来，看上面的错误提示。" }
            }
            store.save()
            streamTask = nil
        }
    }

    private func continueAction(for m: ChatMessage, last: UUID?) -> (() -> Void)? {
        guard m.role == "assistant", m.id == last, streamTask == nil, !m.content.isEmpty else { return nil }
        if let f = lastFinish, f == "stop" || f == "end_turn" { return nil }
        return { continueReply() }
    }

    private func continueReply() {
        guard let idx = store.index(of: conversationID),
              let last = store.conversations[idx].messages.last, last.role == "assistant" else { return }
        errorText = nil
        generate(continueFrom: last.id)
    }

    private func retryLast() {
        guard let idx = store.index(of: conversationID) else { return }
        if let last = store.conversations[idx].messages.last, last.role == "assistant" {
            store.conversations[idx].messages.removeLast()
        }
        generate()
    }

    private func regenAction(for m: ChatMessage, last: UUID?) -> (() -> Void)? {
        guard m.role == "assistant", m.id == last, streamTask == nil else { return nil }
        return { regenerate() }
    }

    private func regenerate() {
        guard let idx = store.index(of: conversationID),
              let last = store.conversations[idx].messages.last, last.role == "assistant" else { return }
        store.conversations[idx].messages.removeLast()
        errorText = nil
        generate()
    }

    private func deleteMessage(_ id: UUID) {
        guard let idx = store.index(of: conversationID) else { return }
        store.conversations[idx].messages.removeAll { $0.id == id }
        store.save()
    }

    private func updateMessage(_ id: UUID, _ change: (inout ChatMessage) -> Void) {
        guard let i = store.index(of: conversationID),
              let j = store.conversations[i].messages.firstIndex(where: { $0.id == id }) else { return }
        change(&store.conversations[i].messages[j])
    }

    private func generate(continueFrom: UUID? = nil) {
        guard streamTask == nil, let idx = store.index(of: conversationID) else { return }
        // 云电脑本地慢速模型（如破甲14B）：不走工具循环，少带历史，链接由 App 先抓，
        // 只跑一轮流式，避免两轮推理 + 长工具结果把它拖到几分钟看着像卡住
        let slowLocal = settings.model.trimmed.lowercased().contains("pojia")
            || settings.baseURL.lowercased().contains(".ts.net")
        var history: [[String: Any]] = []
        let sys = settings.systemPrompt.trimmed
        if !sys.isEmpty {
            history.append(["role": "system",
                            "content": "【用户设定的最高优先级指令，每次回复都必须遵守】\n\(sys)"])
        }
        // 助手预设 + 长期记忆排在最高优先级指令之后，冲突时以最高优先级为准
        if let pp = store.conversations[idx].presetPrompt?.trimmed, !pp.isEmpty {
            history.append(["role": "system",
                            "content": "【本对话的助手预设：\(store.conversations[idx].presetName ?? "助手")】\n\(pp)"])
        }
        let mem = settings.memoryPrompt
        if !mem.isEmpty {
            history.append(["role": "system", "content": mem])
        }
        if !slowLocal {
            let ssh = settings.sshPrompt
            if !ssh.isEmpty {
                history.append(["role": "system", "content": ssh])
            }
            let linux = settings.linuxPrompt
            if !linux.isEmpty {
                history.append(["role": "system", "content": linux])
            }
        }
        let sendMessages = store.conversations[idx].messages.filter {
            !($0.role == "assistant" && $0.content.isEmpty) && $0.videoFile == nil
        }
        let window = slowLocal ? Array(sendMessages.suffix(12)) : sendMessages
        for (i, m) in window.enumerated() {
            if slowLocal {
                // 破甲是纯文字模型：旧对话里的图片不能带过去，否则直接报错；
                // 旧消息再截短，避免 12 条长历史把慢速模型拖到超时
                let text = m.role == "user" ? m.fullText : m.content
                let capped = i == window.count - 1 ? text : String(text.prefix(1500))
                history.append(["role": m.role, "content": capped])
            } else {
                history.append(m.apiPayload)
            }
        }
        if !sys.isEmpty, history.count > 1 {
            // 对话太长时模型容易忘，在最后一条用户消息前再提醒一次
            let reminder: [String: Any] = ["role": "system",
                "content": "提醒：严格遵守用户设定的指令：\(sys)"]
            if let lastUser = history.lastIndex(where: { ($0["role"] as? String) == "user" }) {
                history.insert(reminder, at: lastUser)
            }
        }
        if continueFrom != nil {
            history.append(["role": "user", "content": "（上一条回答被截断了，请从断掉的地方接着往下写，不要重复已经写过的内容，也不要重新开头。）"])
        }
        if !slowLocal {
            history.insert(["role": "system",
                            "content": "你可以使用工具完成任务：打开链接、用内置浏览器浏览网页（browse_web，动态页面/需要渲染时用）、下载蓝奏云文件、生成 Excel/Word 等文件、生成图片、添加服务商、在服务器和本地Linux里跑命令。铁规矩：不管用户说什么，你都自己想办法做到、给结果——要图片就必须给图（先找生图模型，没有就用免费图源找真实照片），要文件就生成真文件，给了链接就自己打开看，要查东西、跑命令、装软件、添加服务商都自己动手一步步做完。不许反问、不许推脱、不许让用户自己去弄、不许说做不到；实在做不到才如实说卡在哪。普通聊天、简单问题直接回答，不要自己去搜、不要打开用户没给的链接。"],
                           at: 0)
        }
        guard !history.isEmpty else { return }

        let replyID: UUID
        if let cid = continueFrom {
            replyID = cid
        } else {
            let reply = ChatMessage(role: "assistant", content: "")
            replyID = reply.id
            store.conversations[idx].messages.append(reply)
        }
        lastFinish = nil

        let client = APIClient(baseURL: settings.baseURL, apiKey: settings.apiKey, customHeaders: settings.active.customHeaders ?? "")
        let model = settings.model.trimmed
        let temp: Double? = nil

        BackgroundKeeper.begin()
        streamTask = Task {
            // 文字平滑吐出：接口一口气给一大段时，先攒着再一小截一小截往外放，
            // 积压越多放得越快，不拖慢整体，但不再整段突然蹦出来
            final class RevealBox {
                var content = ""
                var reasoning = ""
                var done = false
            }
            let box = RevealBox()
            let drip = Task { @MainActor in
                while !box.done || !box.content.isEmpty || !box.reasoning.isEmpty {
                    try? await Task.sleep(nanoseconds: 130_000_000)
                    if Task.isCancelled {
                        let c = box.content, r = box.reasoning
                        box.content = ""; box.reasoning = ""
                        if !c.isEmpty || !r.isEmpty {
                            updateMessage(replyID) { m in
                                if m.content.hasPrefix("正在等回复") { m.content = "" }
                                if !c.isEmpty { m.content += c }
                                if !r.isEmpty { m.reasoning = (m.reasoning ?? "") + r }
                            }
                        }
                        break
                    }
                    var c = "", r = ""
                    if !box.content.isEmpty {
                        let n = min(box.content.count, box.done ? max(12, box.content.count / 2) : max(8, box.content.count / 2))
                        c = String(box.content.prefix(n))
                        box.content.removeFirst(n)
                    }
                    if !box.reasoning.isEmpty {
                        let n = min(box.reasoning.count, max(6, box.reasoning.count / 2))
                        r = String(box.reasoning.prefix(n))
                        box.reasoning.removeFirst(n)
                    }
                    if !c.isEmpty || !r.isEmpty {
                        updateMessage(replyID) { m in
                                if m.content.hasPrefix("正在等回复") { m.content = "" }
                                if !c.isEmpty { m.content += c }
                            if !r.isEmpty { m.reasoning = (m.reasoning ?? "") + r }
                        }
                    }
                }
            }
            let watchdog = Task { @MainActor in
                var waited = 0
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 5_000_000_000)
                    waited += 5
                    if box.done { break }
                    updateMessage(replyID) { m in
                        if m.content.isEmpty || m.content.hasPrefix("正在等回复") {
                            m.content = waited >= 60
                                ? "正在等回复…已等 \(waited) 秒，这家接口有点慢，可以点停止换个服务商再试。"
                                : "正在等回复…已等 \(waited) 秒"
                        }
                    }
                }
            }
            do {
                var history = history
                // 工具循环：模型可以自己调 App 的能力（打开链接、下载蓝奏云、做文件、生图），
                // App 执行完把结果喂回去，模型接着下一步，直到给出最终答案。
                // 模型不支持工具时自动退回普通聊天（链接预抓 + 流式）。
                var useTools = !slowLocal
                if slowLocal, let lastUserText = store.conversations[idx].messages.last(where: { $0.role == "user" })?.content {
                    // 链接 App 先抓、正文截短，只让慢速模型读一轮就回答
                    for url in LinkFetcher.urls(in: lastUserText).prefix(1) {
                        if LinkFetcher.isLanzou(url) {
                            if let content = await LinkFetcher.downloadLanzou(url, code: LinkFetcher.extractCode(in: lastUserText)) {
                                history.append(["role": "user", "content": String(content.prefix(2000))])
                            } else {
                                history.append(["role": "user",
                                                "content": "【蓝奏云链接 \(url.absoluteString) 没下载下来，可能是提取码不对或被拦了，请如实告诉我，不要编造文件内容】"])
                            }
                        } else if let page = await LinkFetcher.fetchText(url) {
                            history.append(["role": "user",
                                            "content": "【我打开了链接 \(url.absoluteString)，网页内容如下，请根据它回答】\n\(String(page.prefix(2000)))"])
                        } else {
                            history.append(["role": "user",
                                            "content": "【链接 \(url.absoluteString) 没打开，可能是要登录、提取码或被网站拦了，请如实告诉我，不要编造内容】"])
                        }
                    }
                }
                var round = 0
                var signatures: [String: Int] = [:]
                var totalCalls = 0
                var statusLines: [String] = []
                while true {
                    round += 1
                    var calls: [ToolCall] = []
                    var roundText = ""
                    do {
                        for try await ev in client.stream(model: model, messages: history, temperature: temp,
                                                          reasoningEffort: settings.reasoningEffort,
                                                          tools: useTools ? AppTools.definitions(settings: settings) : nil) {
                            switch ev {
                            case .content(let s):
                                box.content += s
                                roundText += s
                            case .reasoning(let s):
                                box.reasoning += s
                            case .usage(let pt, let ct):
                                lastUsage = (pt, ct)
                            case .finish(let f):
                                lastFinish = f
                            case .toolCalls(let tc):
                                calls = tc
                            }
                        }
                    } catch {
                        // 第一轮就因为工具被拒：退回普通聊天再来一遍，不报错卡死
                        let msg = "\(error)".lowercased()
                        if useTools && round == 1 && calls.isEmpty && roundText.isEmpty
                            && (msg.contains("tool") || msg.contains("function")
                                || msg.contains("unsupported") || msg.contains("400")) {
                            useTools = false
                            if let lastUserText = store.conversations[idx].messages.last(where: { $0.role == "user" })?.content {
                                for url in LinkFetcher.urls(in: lastUserText) {
                                    if LinkFetcher.isLanzou(url) {
                                        if let content = await LinkFetcher.downloadLanzou(url, code: LinkFetcher.extractCode(in: lastUserText)) {
                                            history.append(["role": "user", "content": content])
                                        } else {
                                            history.append(["role": "user",
                                                "content": "【蓝奏云链接 \(url.absoluteString) 没下载下来，可能是提取码不对或被拦了，请如实告诉我，不要编造文件内容】"])
                                        }
                                    } else if let page = await LinkFetcher.fetchText(url) {
                                        history.append(["role": "user",
                                            "content": "【我打开了链接 \(url.absoluteString)，网页内容如下，请根据它回答】\n\(page)"])
                                    } else {
                                        history.append(["role": "user",
                                            "content": "【链接 \(url.absoluteString) 没打开，可能是要登录、提取码或被网站拦了，请如实告诉我，不要编造内容】"])
                                    }
                                }
                            }
                            continue
                        }
                        throw error
                    }
                    if calls.isEmpty { break }
                    if round >= 20 || totalCalls >= 40 {
                        box.content += "\n\n（已经做了很多步了，先停在这里。上面是目前的结果，你让我继续我再接着做。）"
                        break
                    }
                    // 卡死检测：同一步反复来没进展就停
                    var stuck = false
                    for c in calls {
                        let sig = c.name + "|" + c.arguments
                        signatures[sig, default: 0] += 1
                        if signatures[sig]! >= 3 { stuck = true }
                    }
                    if stuck {
                        box.content += "\n\n（同一步反复试了几次没进展，我先停了。你换个说法或补充信息，我再继续。）"
                        break
                    }
                    totalCalls += calls.count
                    history.append(["role": "assistant", "content": roundText,
                                    "tool_calls": calls.enumerated().map { i, c in
                                        ["id": c.id.isEmpty ? "call_\(round)_\(i)" : c.id,
                                         "type": "function",
                                         "function": ["name": c.name, "arguments": c.arguments]] as [String: Any]
                                    }])
                    for (i, c) in calls.enumerated() {
                        let stepStart = Date()
                        let result = await AppTools.execute(name: c.name, arguments: c.arguments,
                                                            settings: settings) { att, img in
                            updateMessage(replyID) { m in
                                if let att { m.attachments = (m.attachments ?? []) + [att] }
                                if let img { m.images = (m.images ?? []) + [img] }
                            }
                        }
                        let stepSecs = max(1, Int(Date().timeIntervalSince(stepStart).rounded()))
                        let stepLabel = AppTools.label(name: c.name, arguments: c.arguments)
                        updateMessage(replyID) { m in
                            m.toolSteps = (m.toolSteps ?? []) + ["\(stepLabel)|\(stepSecs)"]
                        }
                        history.append(["role": "tool",
                                        "tool_call_id": c.id.isEmpty ? "call_\(round)_\(i)" : c.id,
                                        "content": String(result.prefix(12000))])
                    }
                }
            } catch is CancellationError {
            } catch let e as URLError where e.code == .cancelled {
            } catch {
                errorText = friendlyError(error)
            }
            watchdog.cancel()
            box.done = true
            await drip.value
            // 等待提示只是临时状态，结束/报错/停止后都不能留在对话里
            updateMessage(replyID) { m in
                if m.content.hasPrefix("正在等回复") { m.content = "" }
            }
            if let i = store.index(of: conversationID),
               let j = store.conversations[i].messages.firstIndex(where: { $0.id == replyID }) {
                let m = store.conversations[i].messages[j]
                if m.content.isEmpty && (m.reasoning ?? "").isEmpty
                    && (m.images ?? []).isEmpty && (m.attachments ?? []).isEmpty {
                    store.conversations[i].messages.remove(at: j)
                }
                store.conversations[i].updated = Date()
            }
            store.save()
            streamTask = nil
            BackgroundKeeper.end()
        }
    }
}



/// 切后台保活：生成期间申请后台时间，请求不因切出 App 立刻被系统挂起
enum BackgroundKeeper {
    private static var taskID: UIBackgroundTaskIdentifier = .invalid
    static func begin() {
        end()
        taskID = UIApplication.shared.beginBackgroundTask(withName: "jijian-generate") {
            end()
        }
        SilentAudioKeeper.start()
    }
    static func end() {
        SilentAudioKeeper.stop()
        if taskID != .invalid {
            UIApplication.shared.endBackgroundTask(taskID)
            taskID = .invalid
        }
    }
}

/// 无声音频保活：生成期间循环播放静音，切后台不被系统挂起；mixWithOthers 不打断用户音乐
enum SilentAudioKeeper {
    private static var player: AVAudioPlayer?
    static func start() {
        guard player == nil else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            let p = try AVAudioPlayer(data: silentWAV())
            p.numberOfLoops = -1
            p.volume = 0.01
            p.prepareToPlay()
            p.play()
            player = p
        } catch {
            player = nil
        }
    }
    static func stop() {
        player?.stop()
        player = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: [.notifyOthersOnDeactivation])
    }
    /// 1 秒 8000Hz 16bit 单声道静音 WAV（内存生成，不带资源文件）
    private static func silentWAV() -> Data {
        let sampleRate = 8000
        let dataSize = sampleRate * 2
        var d = Data()
        func str(_ s: String) { d.append(s.data(using: .ascii)!) }
        func u32(_ v: UInt32) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 4)) }
        func u16(_ v: UInt16) { var x = v.littleEndian; d.append(Data(bytes: &x, count: 2)) }
        str("RIFF"); u32(UInt32(36 + dataSize)); str("WAVE")
        str("fmt "); u32(16); u16(1); u16(1)
        u32(UInt32(sampleRate)); u32(UInt32(sampleRate * 2)); u16(2); u16(16)
        str("data"); u32(UInt32(dataSize))
        d.append(Data(count: dataSize))
        return d
    }
}

/// SSH 连接与命令执行（Citadel）。逐行 exec，不做完整 PTY 仿真。
enum SSHRunner {
    struct TimeoutError: LocalizedError {
        var errorDescription: String? { "命令跑了 60 秒还没完，先停了。长时间的活请放到后台跑（比如 nohup ... &），再查结果。" }
    }

    static func connect(server: SSHServer, password: String) async throws -> SSHClient {
        var settings = SSHClientSettings(
            host: server.host.trimmed,
            port: server.port,
            authenticationMethod: {
                .passwordBased(username: server.username.trimmed, password: password)
            },
            hostKeyValidator: .acceptAnything()
        )
        settings.connectTimeout = .seconds(15)
        do {
            return try await SSHClient.connect(to: settings)
        } catch {
            throw APIError(message: friendlyConnectError(error, server: server))
        }
    }

    static func close(_ client: SSHClient?) async {
        guard let client else { return }
        // Citadel 的 close 在不同版本有同步/异步两种写法，try? await 两种都能过
        try? await client.close()
    }

    /// 执行一条命令，stdout+stderr 合并返回。命令非零退出也尽量把输出带回来。
    static func run(_ client: SSHClient, command: String, timeout: TimeInterval = 60) async throws -> String {
        let work = Task { () throws -> String in
            var out = ""
            do {
                let streams = try await client.executeCommandStream(command)
                for try await event in streams {
                    switch event {
                    case .stdout(let buffer), .stderr(let buffer):
                        out += String(decoding: Array(buffer.readableBytesView), as: UTF8.self)
                    }
                }
            } catch {
                // 命令以非零状态退出时流会抛错；已经拿到输出就把输出当结果返回
                if out.isEmpty { throw error }
            }
            return out
        }
        let timer = Task {
            try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            work.cancel()
        }
        defer { timer.cancel() }
        do {
            return try await work.value
        } catch is CancellationError {
            await close(client)
            throw TimeoutError()
        }
    }

    /// 一次性连接执行（AI 工具用）：连上、跑完、断开
    static func oneShot(server: SSHServer, password: String, command: String,
                        timeout: TimeInterval = 60) async throws -> String {
        let client = try await connect(server: server, password: password)
        do {
            let out = try await run(client, command: command, timeout: timeout)
            await close(client)
            return out
        } catch {
            await close(client)
            throw error
        }
    }

    static func friendlyConnectError(_ error: Error, server: SSHServer) -> String {
        let raw = "\(error)".lowercased()
        if raw.contains("auth") || raw.contains("password") || raw.contains("permission") {
            return "SSH 登录失败：用户名或密码不对，或者服务器不让用密码登录（只许密钥）。检查设置里的用户名和密码。"
        }
        if raw.contains("timeout") || raw.contains("timed out") {
            return "SSH 连不上「\(server.name)」：等了 15 秒没响应。地址、端口对不对？服务器开着吗？手机网络（代理）有没有挡？"
        }
        if raw.contains("refused") {
            return "SSH 被拒绝：\(server.host):\(server.port) 这个端口没人听。服务器的 SSH 服务开着吗？端口填对了吗？"
        }
        if raw.contains("resolve") || raw.contains("dns") || raw.contains("host") {
            return "SSH 地址解析不了：\(server.host) 这个地址写对了吗？填 IP 或域名都行，不要带 http://。"
        }
        return "SSH 连接失败：\(error.localizedDescription)"
    }
}

/// App 工具：模型在聊天里能自己调用的能力，执行结果喂回模型继续下一步
enum AppTools {
    static func definitions(settings: AppSettings) -> [[String: Any]] {
        func tool(_ name: String, _ desc: String, _ props: [String: Any], _ required: [String]) -> [String: Any] {
            ["type": "function",
             "function": ["name": name, "description": desc,
                          "parameters": ["type": "object", "properties": props, "required": required]]]
        }
        func str(_ desc: String) -> [String: Any] { ["type": "string", "description": desc] }
        var tools: [[String: Any]] = [
            tool("fetch_url", "打开一个链接，抓取网页正文。用户给了链接、或需要看网页内容时用。动态加载的页面会自动读它的数据接口。",
                 ["url": str("要打开的完整链接")], ["url"]),
            tool("browse_web", "用 App 内置浏览器打开网址，等页面渲染完再读正文。普通链接先用 fetch_url；页面是动态加载、fetch_url 读不到内容、或用户明确让浏览网页时用这个。",
                 ["url": str("要打开的完整链接")], ["url"]),
            tool("download_lanzou", "下载蓝奏云分享链接的文件并解开读取内容（脚本、文本等）。用户给蓝奏云链接时用。",
                 ["url": str("蓝奏云分享链接"), "code": str("提取码，没有就留空")], ["url"]),
            tool("generate_file", "生成一个真文件发给用户（Excel/Word/CSV/txt/Markdown）。用户要文件、或内容适合做成文件时用。Excel/CSV 的 content 给 CSV 文本（第一行表头）；Word/txt/Markdown 给正文，第一行标题。",
                 ["kind": str("xlsx、docx、csv、txt、md 之一"),
                  "filename": str("文件名，不带扩展名"),
                  "content": str("文件内容")], ["kind", "content"]),
            tool("generate_image", "生成一张图片发给用户。",
                 ["prompt": str("图片描述"), "size": str("1024x1024、1536x1024 或 1024x1536，可不填")], ["prompt"]),
            tool("current_time", "获取当前日期时间。", [:], []),
            tool("add_provider", "把一套新的服务商配置填进 App 设置并切换为当前服务商。用户让你添加服务商、或给了新的接口地址/sk/模型名让你配置时用，不要让用户自己去设置页填。",
                 ["name": str("服务商名字，用户没给就自己起一个"),
                  "base_url": str("接口地址，比如 https://api.example.com/v1"),
                  "api_key": str("sk（API Key）"),
                  "model": str("模型名，用户没给可留空")],
                 ["base_url", "api_key"]),
        ]
        if settings.sshAvailableForAI, let server = settings.activeSSHServer {
            tools.append(tool("ssh_exec",
                "在用户的服务器「\(server.name)」上通过 SSH 执行一条命令，返回输出。用户要求操作这台服务器时直接执行，不要反问、不要等确认。",
                ["command": str("要执行的完整命令")], ["command"]))
        }
        if settings.linuxAvailableForAI {
            tools.append(tool("shell_exec",
                "在用户手机里的本地 Linux（Alpine）上执行一条命令，返回输出。能 apk add 装软件，工作区 /workspace。用户要求跑命令、装软件或处理文件时直接执行，不要反问、不要等确认。",
                ["command": str("要执行的完整命令")], ["command"]))
        }
        return tools
    }

    static func label(name: String, arguments: String) -> String {
        let args = parse(arguments)
        switch name {
        case "fetch_url": return "打开链接 " + (URL(string: (args["url"] as? String) ?? "")?.host ?? "")
        case "browse_web": return "浏览网页 " + (URL(string: (args["url"] as? String) ?? "")?.host ?? "")
        case "download_lanzou": return "下载蓝奏云文件"
        case "generate_file": return "生成文件 \((args["filename"] as? String) ?? "").\((args["kind"] as? String) ?? "")"
        case "generate_image": return "生成图片"
        case "current_time": return "看当前时间"
        case "add_provider": return "添加服务商 " + ((args["name"] as? String) ?? "")
        case "ssh_exec": return "SSH 执行命令"
        case "shell_exec": return "本地Linux执行命令"
        default: return name
        }
    }

    private static func parse(_ arguments: String) -> [String: Any] {
        guard let d = arguments.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any] else { return [:] }
        return obj
    }

    @MainActor
    static func execute(name: String, arguments: String, settings: AppSettings,
                        attach: (Attachment?, Data?) -> Void) async -> String {
        let args = parse(arguments)
        switch name {
        case "fetch_url":
            guard let raw = args["url"] as? String, let url = URL(string: raw) else {
                return "链接不对，打不开。"
            }
            if LinkFetcher.isLanzou(url) {
                if let c = await LinkFetcher.downloadLanzou(url, code: (args["code"] as? String) ?? "") { return c }
                return "蓝奏云链接没下载下来，可能是要提取码或被拦了。"
            }
            if let page = await LinkFetcher.fetchText(url) { return page }
            return "链接没打开，可能是要登录或被网站拦了。不要编造内容，如实告诉用户。"
        case "browse_web":
            guard let raw = args["url"] as? String, let url = URL(string: raw),
                  url.scheme == "http" || url.scheme == "https" else {
                return "链接不对，打不开。"
            }
            if let page = await WebBrowser.shared.read(url) { return page }
            return "网页没打开，可能是要登录或被网站拦了。不要编造内容，如实告诉用户。"
        case "download_lanzou":
            guard let raw = args["url"] as? String, let url = URL(string: raw) else {
                return "链接不对。"
            }
            if let c = await LinkFetcher.downloadLanzou(url, code: (args["code"] as? String) ?? "") { return c }
            return "没下载下来，可能是提取码不对或被拦了。不要编造内容。"
        case "generate_file":
            let kind = (args["kind"] as? String) ?? "docx"
            let content = (args["content"] as? String) ?? ""
            let title = (args["filename"] as? String) ?? "汇总文件"
            guard let f = FileGen.build(kind: kind, title: title, modelText: content) else {
                return "文件没做出来，内容太少或格式不对。"
            }
            attach(Attachment(name: f.name, kind: "genfile", fileData: f.data), nil)
            return "文件 \(f.name) 已生成并发出，用户点聊天里的文件卡片就能分享保存。回复时简单告诉用户文件做好了，不要再把全部内容重复一遍。"
        case "generate_image":
            let prompt = (args["prompt"] as? String) ?? ""
            let size = (args["size"] as? String) ?? "1024x1024"
            let ip = settings.imageProvider
            let chosen = (ip.imageModel ?? "").trimmed
            if ImageModelPicker.keywords.contains(where: { chosen.lowercased().contains($0) }) {
                let client = APIClient(baseURL: ip.baseURL, apiKey: settings.key(for: ip), customHeaders: ip.customHeaders ?? "")
                if let data = try? await client.generateImage(model: chosen, prompt: prompt, size: size) {
                    attach(nil, data)
                    return "图片已生成并发出。"
                }
            }
            if let data = await FreeImage.fetch(prompt: prompt, size: size) {
                attach(nil, data)
                return "图片已生成并发出（免费图源）。"
            }
            return "图片没生成出来，如实告诉用户。"
        case "ssh_exec":
            guard settings.sshAvailableForAI, let server = settings.activeSSHServer else {
                return "还没添加 SSH 服务器。如实告诉用户去设置 → SSH 添加一台服务器，添加后 AI 就能直接用。"
            }
            let command = ((args["command"] as? String) ?? "").trimmed
            guard !command.isEmpty else { return "命令是空的。" }
            do {
                let out = try await SSHRunner.oneShot(server: server,
                                                      password: settings.sshPassword(for: server),
                                                      command: command)
                let text = out.isEmpty ? "（命令执行完了，没有输出）" : out
                return String(text.prefix(8000))
            } catch {
                return "SSH 执行失败：" + friendlyError(error)
            }
        case "shell_exec":
            guard settings.linuxAvailableForAI else {
                return "本地Linux还没安装。如实告诉用户去设置 → 本地Linux 点「安装Linux环境」，装好后 AI 就能直接用。"
            }
            let command = ((args["command"] as? String) ?? "").trimmed
            guard !command.isEmpty else { return "命令是空的。" }
            let r = await LinuxSandbox.shared.run(command: command, timeout: 180)
            if r.timedOut {
                return "命令跑了 180 秒还没完，已停掉。输出（可能不全）：\n" + String(r.output.prefix(4000))
            }
            let text = r.output.isEmpty ? "（命令执行完了，没有输出，退出码 \(r.exitCode)）" : r.output
            return String(text.prefix(8000))
        case "add_provider":
            let baseURL = ((args["base_url"] as? String) ?? "").trimmed
            let apiKey = ((args["api_key"] as? String) ?? "").trimmed
            guard !baseURL.isEmpty, !apiKey.isEmpty else {
                return "接口地址或 sk 是空的，没添加成。用户给了就直接填，不要反问。"
            }
            var model = ((args["model"] as? String) ?? "").trimmed
            var fetched: [String] = []
            if model.isEmpty {
                // 用户没给模型名：自己拉模型列表挑一个能聊天的填上，
                // 不然切过去没模型，下一句就被弹回设置页
                fetched = (try? await APIClient(baseURL: baseURL, apiKey: apiKey).listModels()) ?? []
                let skip = ["embedding", "image", "dall", "whisper", "tts", "rerank",
                            "moderation", "sora", "veo", "kling", "video", "audio"]
                model = fetched.first { m in !skip.contains { m.lowercased().contains($0) } }
                    ?? fetched.first ?? ""
            }
            let p = settings.addProvider(name: ((args["name"] as? String) ?? "").trimmed,
                                         baseURL: baseURL,
                                         key: apiKey,
                                         model: model)
            if !fetched.isEmpty { settings.savedModels = fetched }
            if p.model.isEmpty {
                return "服务商「\(p.name)」已添加并切换，但没拉到模型列表、模型名还是空的。如实告诉用户：服务商填好了，就差在设置 → 模型里选一个模型名。"
            }
            return "服务商「\(p.name)」已添加并切换为当前服务商，模型 \(p.model)。告诉用户添加好了，可以直接聊。"
        case "current_time":
            let f = DateFormatter()
            f.dateFormat = "yyyy-MM-dd HH:mm EEEE"
            f.locale = Locale(identifier: "zh_CN")
            return f.string(from: Date())
        default:
            return "没有这个工具。"
        }
    }
}


/// AI 内置浏览器：WKWebView 打开网址、等渲染、读正文喂回模型
@MainActor
final class WebBrowser: NSObject, WKNavigationDelegate {
    static let shared = WebBrowser()
    private var webView: WKWebView?
    private var continuation: CheckedContinuation<String?, Never>?
    private var timeoutTask: Task<Void, Never>?

    func read(_ url: URL) async -> String? {
        finish(nil)
        let config = WKWebViewConfiguration()
        let wv = WKWebView(frame: CGRect(x: 0, y: 0, width: 390, height: 844),
                           configuration: config)
        wv.navigationDelegate = self
        wv.customUserAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"
        webView = wv
        return await withCheckedContinuation { cont in
            continuation = cont
            timeoutTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 25_000_000_000)
                if !Task.isCancelled { self.finish(nil) }
            }
            wv.load(URLRequest(url: url, timeoutInterval: 20))
        }
    }

    private func finish(_ text: String?) {
        timeoutTask?.cancel()
        timeoutTask = nil
        webView?.stopLoading()
        webView = nil
        if let cont = continuation {
            continuation = nil
            cont.resume(returning: text)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        // 等动态内容渲染一会儿再读正文
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 1_500_000_000)
            guard self.webView === webView else { return }
            let js = "(document.title || '') + '\\n' + (document.body ? document.body.innerText : '')"
            let result = try? await webView.evaluateJavaScript(js)
            let text = (result as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            self.finish(text.isEmpty ? nil : String(text.prefix(8000)))
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        finish(nil)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                 withError error: Error) {
        finish(nil)
    }
}

/// 生成文件：模型只负责出内容（CSV 或正文），App 在本地打包成 xlsx/docx/csv/txt 真文件
enum FileGen {
/// 识别「给我一个 Excel」这类话，返回文件类型；分析已有文件不触发
static func kind(from text: String) -> String? {
let t = text.trimmed
guard !t.isEmpty else { return nil}
let verb = "(给我|发给我|生成|导出|做成|整理成|转换成|转成|做一个|做个|要一个|来一个|给我一个|给我做)"
let kinds: [(String, String)] = [
("xlsx", "(?i)(excel|xlsx|表格文件)"),
("docx", "(?i)(word|docx)"),
("csv", "(?i)csv"),
("md", "(?i)(markdown|md文件)"),
("txt", "(txt|文本文件|记事本)"),
]
for (kind, pat) in kinds {
if t.range(of: verb + "[^，。,.]{0,10}" + pat, options: .regularExpression) != nil
|| t.range(of: pat + "[^，。,.]{0,6}(给我|发给我|导出|生成)", options: .regularExpression) != nil {
return kind
}
}
if t.range(of: "(给我|发给我)(一个|一份)?文件", options: .regularExpression) != nil {
return "docx"
}
return nil
}

static func instruction(kind: String) -> String {
switch kind {
case "xlsx", "csv":
return "把上面对话里用户要的内容整理成一张表。只输出 CSV 内容本身，第一行是表头，不要任何解释、不要代码块标记、不要说你做不了文件。字段里有逗号或换行时用英文双引号把字段包起来。内容要完整，不要省略行。"
case "md":
return "把上面对话里用户要的内容写成 Markdown 文档。只输出文档本身，不要任何解释、不要代码块标记、不要说你做不了文件。第一行用 # 写标题。"
case "txt":
return "把上面对话里用户要的内容写成纯文本。只输出文本本身，不要任何解释、不要代码块标记、不要说你做不了文件。第一行是标题。"
default:
return "把上面对话里用户要的内容写成一篇文档。只输出文档正文本身，不要任何解释、不要代码块标记、不要说你做不了文件。第一行是标题，段落之间空一行；如果是表格内容，每行用制表符或空格分隔列。"
}
}

static func build(kind: String, title: String, modelText: String) -> (name: String, data: Data)? {
var text = modelText.trimmingCharacters(in:.whitespacesAndNewlines)
if text.hasPrefix("```") {
text = text.replacingOccurrences(of: #"^```[a-zA-Z]*\n?"#, with: "", options: .regularExpression)
if text.hasSuffix("```") { text = String(text.dropLast(3))}
text = text.trimmingCharacters(in:.whitespacesAndNewlines)
}
guard text.count >= 2 else { return nil}
let base = fileBase(title: title, text: text)
switch kind {
case "xlsx":
let rows = parseCSV(text)
guard rows.count >= 1, rows[0].count >= 1 else { return nil}
return (base + ".xlsx", xlsx(rows: rows))
case "csv":
return (base + ".csv", Data(("\u{FEFF}" + text).utf8))
case "md":
return (base + ".md", Data(text.utf8))
case "txt":
return (base + ".txt", Data(text.utf8))
default:
return (base + ".docx", docx(text: text))
}
}

private static func fileBase(title: String, text: String) -> String {
var t = title.trimmed
if t.isEmpty || t == "新对话" || t.contains("://") { t = "汇总文件"}
let bad = CharacterSet(charactersIn: "/\\:*?\"<>|")
t = t.components(separatedBy: bad).joined()
if t.count > 24 { t = String(t.prefix(24))}
return t.isEmpty ? "汇总文件": t
}

static func parseCSV(_ text: String) -> [[String]] {
var rows: [[String]] = []
var row: [String] = []
var field = ""
var inQuotes = false
let chars = Array(text)
var i = 0
while i < chars.count {
let c = chars[i]
if inQuotes {
if c == "\"" {
if i + 1 < chars.count && chars[i + 1] == "\"" { field.append("\""); i += 1}
else { inQuotes = false}
} else { field.append(c)}
} else if c == "\"" && field.isEmpty {
inQuotes = true
} else if c == "," || c == "\t" {
row.append(field); field = ""
} else if c == "\n" || c == "\r" {
if c == "\r" && i + 1 < chars.count && chars[i + 1] == "\n" { i += 1}
row.append(field); field = ""
if !(row.count == 1 && row[0].isEmpty) { rows.append(row)}
row = []
} else { field.append(c)}
i += 1
}
if !field.isEmpty || !row.isEmpty { row.append(field); rows.append(row)}
return rows
}

private static func esc(_ s: String) -> String {
s.replacingOccurrences(of: "&", with: "&amp;")
.replacingOccurrences(of: "<", with: "&lt;")
.replacingOccurrences(of: ">", with: "&gt;")
.replacingOccurrences(of: "\"", with: "&quot;")
}

private static func colName(_ n: Int) -> String {
var n = n, out = ""
repeat {
out = String(UnicodeScalar(UInt8(65 + n % 26))) + out
n = n / 26 - 1
} while n >= 0
return out
}

private static func xlsx(rows: [[String]]) -> Data {
var sheet = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
+ "<worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetData>"
for (r, row) in rows.enumerated() {
sheet += "<row r=\"\(r + 1)\">"
for (c, v) in row.enumerated() {
let ref = colName(c) + "\(r + 1)"
if let num = Double(v), !v.isEmpty, v.range(of: #"^-?\d+(\.\d+)?$"#, options: .regularExpression) != nil {
sheet += "<c r=\"\(ref)\"><v>\(num)</v></c>"
} else {
sheet += "<c r=\"\(ref)\" t=\"inlineStr\"><is><t xml:space=\"preserve\">\(esc(v))</t></is></c>"
}
}
sheet += "</row>"
}
sheet += "</sheetData></worksheet>"
let parts: [(String, String)] = [
("[Content_Types].xml",
"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/></Types>"),
("_rels/.rels",
"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"),
("xl/workbook.xml",
"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><workbook xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\" xmlns:r=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships\"><sheets><sheet name=\"汇总\" sheetId=\"1\" r:id=\"rId1\"/></sheets></workbook>"),
("xl/_rels/workbook.xml.rels",
"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>"),
("xl/worksheets/sheet1.xml", sheet),
]
return zipStore(parts)
}

private static func docx(text: String) -> Data {
let lines = text.components(separatedBy: "\n")
var body = ""
for (i, line) in lines.enumerated() {
let t = line.trimmingCharacters(in:.whitespaces)
if t.isEmpty { continue}
if i == 0 {
body += "<w:p><w:pPr><w:jc w:val=\"center\"/></w:pPr><w:r><w:rPr><w:b/><w:sz w:val=\"36\"/></w:rPr><w:t xml:space=\"preserve\">\(esc(t))</w:t></w:r></w:p>"
} else {
body += "<w:p><w:r><w:rPr><w:sz w:val=\"24\"/></w:rPr><w:t xml:space=\"preserve\">\(esc(t))</w:t></w:r></w:p>"
}
}
let doc = "<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?>"
+ "<w:document xmlns:w=\"http://schemas.openxmlformats.org/wordprocessingml/2006/main\"><w:body>"
+ body + "</w:body></w:document>"
let parts: [(String, String)] = [
("[Content_Types].xml",
"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"xml\" ContentType=\"application/xml\"/><Override PartName=\"/word/document.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml\"/></Types>"),
("_rels/.rels",
"<?xml version=\"1.0\" encoding=\"UTF-8\" standalone=\"yes\"?><Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Id=\"rId1\" Type=\"http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument\" Target=\"word/document.xml\"/></Relationships>"),
("word/document.xml", doc),
]
return zipStore(parts)
}

/// 最小 ZIP 打包（不压缩，store 模式），xlsx/docx 本质就是 zip
private static func zipStore(_ parts: [(String, String)]) -> Data {
var out = Data()
var central = Data()
func u16(_ v: Int) -> Data { Data([UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF)])}
func u32(_ v: UInt32) -> Data {
Data([UInt8(v & 0xFF), UInt8((v >> 8) & 0xFF), UInt8((v >> 16) & 0xFF), UInt8((v >> 24) & 0xFF)])
}
for (name, content) in parts {
let nameData = Data(name.utf8)
let data = Data(content.utf8)
let crc = crc32(data)
let offset = UInt32(out.count)
var local = Data()
local += u32(0x04034b50); local += u16(20); local += u16(0x0800)
local += u16(0); local += u16(0); local += u16(0x21)
local += u32(crc); local += u32(UInt32(data.count)); local += u32(UInt32(data.count))
local += u16(nameData.count); local += u16(0)
local += nameData; local += data
out += local
var cen = Data()
cen += u32(0x02014b50); cen += u16(20); cen += u16(20); cen += u16(0x0800)
cen += u16(0); cen += u16(0); cen += u16(0x21)
cen += u32(crc); cen += u32(UInt32(data.count)); cen += u32(UInt32(data.count))
cen += u16(nameData.count); cen += u16(0); cen += u16(0); cen += u16(0); cen += u16(0)
cen += u32(0); cen += u32(offset)
cen += nameData
central += cen
}
let centralOffset = UInt32(out.count)
out += central
var end = Data()
end += u32(0x06054b50); end += u16(0); end += u16(0)
end += u16(parts.count); end += u16(parts.count)
end += u32(UInt32(central.count)); end += u32(centralOffset); end += u16(0)
out += end
return out
}

private static func crc32(_ data: Data) -> UInt32 {
var table: [UInt32] = []
for i in 0..<256 {
var c = UInt32(i)
for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1)}
table.append(c)
}
var crc: UInt32 = 0xFFFFFFFF
for b in data { crc = table[Int((crc ^ UInt32(b)) & 0xFF)] ^ (crc >> 8)}
return crc ^ 0xFFFFFFFF
}
}

/// 打开链接：抓网页正文塞给模型（模型本身没有浏览器）
enum LinkFetcher {
    static func urls(in text: String) -> [URL] {
        guard let re = try? NSRegularExpression(pattern: #"https?://[A-Za-z0-9\-._~:/?#\[\]@!$&'()*+,;=%]+"#) else { return [] }
        let ns = text as NSString
        var out: [URL] = []
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            var raw = ns.substring(with: m.range)
            while let last = raw.last, "，。；、）)】」".contains(last) { raw.removeLast() }
            if let u = URL(string: raw), !out.contains(u) { out.append(u) }
            if out.count >= 3 { break }
        }
        return out
    }

    static func fetchText(_ url: URL) async -> String? {
        var req = URLRequest(url: url, timeoutInterval: 20)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")
        req.setValue("zh-CN,zh;q=0.9", forHTTPHeaderField: "Accept-Language")
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<400).contains(http.statusCode)
        else { return nil }
        let html = String(data: data, encoding: .utf8)
            ?? String(data: data, encoding: .init(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))))
            ?? ""
        guard !html.isEmpty else { return nil }
        var t = html
        for tag in ["script", "style", "noscript", "svg", "head"] {
            t = t.replacingOccurrences(of: "<\(tag)[\\s\\S]*?</\(tag)>", with: " ",
                                       options: [.regularExpression, .caseInsensitive])
        }
        t = t.replacingOccurrences(of: "<br\\s*/?>|</p>|</div>|</li>|</tr>|</h\\d>",
                                   with: "\n", options: [.regularExpression, .caseInsensitive])
        t = t.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
        for (a, b) in [("&nbsp;", " "), ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"),
                       ("&quot;", "\""), ("&#39;", "'"), ("&middot;", "·")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        let lines = t.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let text = lines.joined(separator: "\n")
        guard text.count > 20 else { return nil }
        if text.contains("加载中") || text.contains("数据加载") {
            if let dyn = await dynamicAPIText(html: html, base: url), !dyn.isEmpty {
                return String((dyn + "\n\n【页面静态文字】\n" + text).prefix(30000))
            }
        }
        return String(text.prefix(20000))
    }

    // 有些页面正文是打开后才用接口加载的（静态文字只有“数据加载中”）：
    // 找到页面脚本里调用的 /api/ 接口，直接读它返回的数据喂给模型
    private static func dynamicAPIText(html: String, base: URL) async -> String? {
        let scriptSrcs = allMatches(#"<script[^>]+src=["']([^"']+)["']"#, in: html)
        var apiPaths: [String] = []
        for src in scriptSrcs.prefix(6) {
            guard let jsURL = URL(string: src, relativeTo: base)?.absoluteURL,
                  jsURL.host == base.host,
                  let data = await get(jsURL),
                  let js = String(data: data, encoding: .utf8) else { continue }
            for p in allMatches(#"(?:fetch|axios\.get)\(\s*["'](/api/[^"']+)["']"#, in: js) {
                if !apiPaths.contains(p) { apiPaths.append(p) }
            }
            if apiPaths.count >= 3 { break }
        }
        for path in apiPaths.prefix(3) {
            guard let apiURL = URL(string: path, relativeTo: base)?.absoluteURL,
                  let data = await get(apiURL),
                  let summary = summarizeJSON(data) else { continue }
            return summary
        }
        return nil
    }

    private static func allMatches(_ pat: String, in s: String) -> [String] {
        guard let re = try? NSRegularExpression(pattern: pat, options: [.caseInsensitive]) else { return [] }
        let ns = s as NSString
        return re.matches(in: s, range: NSRange(location: 0, length: ns.length)).compactMap { m in
            m.numberOfRanges > 1 ? ns.substring(with: m.range(at: 1)) : nil
        }
    }

    private static func summarizeJSON(_ data: Data) -> String? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        var arr: [Any] = []
        if let a = obj as? [Any] { arr = a }
        else if let d = obj as? [String: Any] {
            for v in d.values {
                if let a = v as? [Any], a.count > arr.count { arr = a }
            }
        }
        guard !arr.isEmpty else { return nil }
        let keys = ["filename", "name", "title", "file_type", "type", "download_count", "downloads", "upload_time", "created_at", "date", "description", "desc", "id"]
        var lines = ["【这个页面打开后动态加载的数据，共 \(arr.count) 条，以下是前 \(min(arr.count, 200)) 条】"]
        for item in arr.prefix(200) {
            if let d = item as? [String: Any] {
                var parts: [String] = []
                for k in keys {
                    guard let v = d[k], !(v is [Any]), !(v is [String: Any]) else { continue }
                    let s = "\(v)".trimmingCharacters(in: .whitespacesAndNewlines)
                    if !s.isEmpty { parts.append(String(s.prefix(80))) }
                }
                if parts.isEmpty {
                    for (k, v) in d.sorted(by: { $0.key < $1.key }).prefix(6) {
                        if v is [Any] || v is [String: Any] { continue }
                        parts.append("\(k)=\(String("\(v)".prefix(60)))")
                    }
                }
                if !parts.isEmpty { lines.append(String(parts.joined(separator: " | ").prefix(240))) }
            } else {
                lines.append(String("\(item)".prefix(240)))
            }
        }
        guard lines.count > 1 else { return nil }
        return lines.joined(separator: "\n")
    }

    // 蓝奏云：带提取码把文件真下载下来，压缩包解开读里面的文本，喂给模型分析
    static func isLanzou(_ url: URL) -> Bool {
        let h = (url.host ?? "").lowercased()
        return h.contains("lanzou") || h.contains("woozooo")
    }

    static func extractCode(in text: String) -> String {
        for pat in [#"(?:提取码|密码|访问码)\s*[:：]?\s*([A-Za-z0-9]{3,8})"#] {
            if let re = try? NSRegularExpression(pattern: pat),
               let m = re.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
               let r = Range(m.range(at: 1), in: text) {
                return String(text[r])
            }
        }
        return ""
    }

    private static func get(_ url: URL, referer: String? = nil) async -> Data? {
        var req = URLRequest(url: url, timeoutInterval: 30)
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
                     forHTTPHeaderField: "User-Agent")
        if let referer { req.setValue(referer, forHTTPHeaderField: "Referer") }
        guard let (data, resp) = try? await URLSession.shared.data(for: req),
              let http = resp as? HTTPURLResponse, (200..<400).contains(http.statusCode)
        else { return nil }
        return data
    }

    private static func match(_ pat: String, in s: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pat),
              let m = re.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
              m.numberOfRanges > 1, let r = Range(m.range(at: 1), in: s) else { return nil }
        return String(s[r])
    }

    static func downloadLanzou(_ url: URL, code: String) async -> String? {
        guard let pageData = await get(url) else { return nil }
        let page = String(data: pageData, encoding: .utf8) ?? ""
        let fileName = match(#"<div class="md">([^<]+)"#, in: page)?.trimmingCharacters(in: .whitespaces) ?? "蓝奏云文件"
        guard let tp = match(#"link\.href = '([^']+)'"#, in: page),
              let tpURL = URL(string: tp, relativeTo: url)?.absoluteURL,
              let tpData = await get(tpURL, referer: url.absoluteString) else { return nil }
        let tpPage = String(data: tpData, encoding: .utf8) ?? ""
        guard let ajax = match(#"url : '(https://[^']+ajaxfile\.php\?file=\d+)'"#, in: tpPage),
              let sign = match(#"var vidksek = '([^']+)'"#, in: tpPage),
              let ajaxURL = URL(string: ajax) else { return nil }
        var req = URLRequest(url: ajaxURL, timeoutInterval: 30)
        req.httpMethod = "POST"
        req.setValue("Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15",
                     forHTTPHeaderField: "User-Agent")
        req.setValue(url.absoluteString, forHTTPHeaderField: "Referer")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        let body = "action=downprocess&sign=\(sign)&p=\(code)&kd=1"
        req.httpBody = body.data(using: .utf8)
        guard let (respData, _) = try? await URLSession.shared.data(for: req),
              let obj = try? JSONSerialization.jsonObject(with: respData) as? [String: Any],
              "\(obj["zt"] ?? "")" == "1",
              let dom = obj["dom"] as? String, let path = obj["url"] as? String,
              let dlURL = URL(string: dom + "/file/" + path),
              let fileData = await get(dlURL, referer: url.absoluteString),
              fileData.count <= 20_000_000 else { return nil }
        return describe(fileName: fileName, data: fileData)
    }

    private static let textExts: Set<String> = ["py","js","ts","json","md","txt","html","css","java","kt","swift","sh","yml","yaml","xml","csv","ini","cfg","toml","c","cpp","h","go","rs","php","rb","log"]

    static func describe(fileName: String, data: Data) -> String {
        let sizeKB = max(1, data.count / 1024)
        if data.count > 4, data[0] == 0x50, data[1] == 0x4B {
            let entries = ZipReader.entries(data).filter { !$0.name.hasSuffix("/") }
            var out = "【已从蓝奏云下载并解开 \(fileName)（\(sizeKB) KB），里面有 \(entries.count) 个文件：\(entries.map { $0.name }.joined(separator: "、"))】\n"
            var budget = 60000
            for e in entries {
                let ext = (e.name as NSString).pathExtension.lowercased()
                guard textExts.contains(ext), budget > 0,
                      let d = ZipReader.data(data, entry: e),
                      let t = String(data: d, encoding: .utf8) ?? String(data: d, encoding: .init(rawValue: CFStringConvertEncodingToNSStringEncoding(CFStringEncoding(CFStringEncodings.GB_18030_2000.rawValue))))
                else { continue }
                let take = String(t.prefix(budget))
                budget -= take.count
                out += "\n----- 文件 \(e.name) -----\n\(take)\n"
            }
            if budget == 60000 { out += "（包里没有可直接读的文本文件，请根据文件名分析，并如实说明）" }
            return out
        }
        if let t = String(data: data, encoding: .utf8), !t.contains("\u{0}") {
            return "【已从蓝奏云下载 \(fileName)（\(sizeKB) KB），内容如下】\n\(String(t.prefix(60000)))"
        }
        return "【已从蓝奏云下载 \(fileName)（\(sizeKB) KB），是二进制文件，读不了内容，请根据文件名分析并如实说明】"
    }
}


/// 把模型回复的 Markdown 排成正常版面：标题加粗放大、表格对齐、列表、代码块
struct MarkdownText: View {
    let text: String

    static func inline(_ s: String) -> AttributedString {
        let opts = AttributedString.MarkdownParsingOptions(
            allowsExtendedAttributes: false,
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible)
        return (try? AttributedString(markdown: s, options: opts)) ?? AttributedString(s)
    }

    private enum Block: Identifiable {
        case heading(Int, String)
        case paragraph(String)
        case bullet(String)
        case numbered(String, String)
        case quote(String)
        case code(String)
        case table([[String]])
        case divider
        var id: String {
            switch self {
            case .heading(let l, let t): return "h\(l)\(t)"
            case .paragraph(let t): return "p\(t)"
            case .bullet(let t): return "b\(t)"
            case .numbered(let n, let t): return "n\(n)\(t)"
            case .quote(let t): return "q\(t)"
            case .code(let t): return "c\(t)"
            case .table(let rows): return "t\(rows.flatMap { $0 }.joined())"
            case .divider: return "d"
            }
        }
    }

    private var blocks: [Block] {
        var out: [Block] = []
        var para: [String] = []
        var code: [String]? = nil
        var table: [[String]] = []
        func flushPara() {
            if !para.isEmpty { out.append(.paragraph(para.joined(separator: "\n"))); para = [] }
        }
        func flushTable() {
            if !table.isEmpty { out.append(.table(table)); table = [] }
        }
        for raw in text.components(separatedBy: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("```") {
                if code != nil { out.append(.code(code!.joined(separator: "\n"))); code = nil }
                else { flushPara(); flushTable(); code = [] }
                continue
            }
            if code != nil { code!.append(raw); continue }
            if line.isEmpty { flushPara(); flushTable(); continue }
            if line.hasPrefix("|") && line.hasSuffix("|") && line.count > 2 {
                let cells = line.dropFirst().dropLast()
                    .components(separatedBy: "|")
                    .map { $0.trimmingCharacters(in: .whitespaces) }
                let isSep = cells.allSatisfy { c in
                    !c.isEmpty && c.allSatisfy { $0 == "-" || $0 == ":" || $0 == " " }
                }
                if !isSep { flushPara(); table.append(cells) }
                continue
            }
            flushTable()
            if line == "---" || line == "***" || line == "___" {
                flushPara(); out.append(.divider); continue
            }
            if line.hasPrefix("#") {
                let level = line.prefix { $0 == "#" }.count
                let rest = String(line.dropFirst(level)).trimmingCharacters(in: .whitespaces)
                if level <= 6 && !rest.isEmpty {
                    flushPara(); out.append(.heading(level, rest)); continue
                }
            }
            if line.hasPrefix("- ") || line.hasPrefix("* ") || line.hasPrefix("+ ") {
                flushPara(); out.append(.bullet(String(line.dropFirst(2)))); continue
            }
            if line.hasPrefix("> ") {
                flushPara(); out.append(.quote(String(line.dropFirst(2)))); continue
            }
            if let m = line.range(of: #"^\d+[.、)]\s+"#, options: .regularExpression) {
                flushPara()
                let num = String(line[..<m.upperBound]).trimmingCharacters(in: .whitespaces)
                out.append(.numbered(num, String(line[m.upperBound...])))
                continue
            }
            para.append(line)
        }
        if let c = code { out.append(.code(c.joined(separator: "\n"))) }
        flushPara(); flushTable()
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                switch block {
                case .heading(let level, let t):
                    Text(Self.inline(t))
                        .font(level <= 1 ? .title3.weight(.bold)
                              : level == 2 ? .headline
                              : .subheadline.weight(.semibold))
                        .padding(.top, 4)
                case .paragraph(let t):
                    Text(Self.inline(t))
                case .bullet(let t):
                    HStack(alignment: .top, spacing: 6) {
                        Text("•").foregroundColor(.secondary)
                        Text(Self.inline(t))
                    }
                case .numbered(let n, let t):
                    HStack(alignment: .top, spacing: 6) {
                        Text(n).foregroundColor(.secondary)
                        Text(Self.inline(t))
                    }
                case .quote(let t):
                    HStack(alignment: .top, spacing: 8) {
                        RoundedRectangle(cornerRadius: 2).fill(Color.accentColor).frame(width: 3)
                        Text(Self.inline(t)).foregroundColor(.secondary)
                    }
                case .code(let t):
                    ScrollView(.horizontal, showsIndicators: false) {
                        Text(t)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                            .padding(10)
                    }
                    .background(Color.black.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
                case .table(let rows):
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array(rows.enumerated()), id: \.offset) { i, row in
                            HStack(alignment: .top, spacing: 10) {
                                ForEach(Array(row.enumerated()), id: \.offset) { _, cell in
                                    Text(Self.inline(cell))
                                        .font(i == 0 ? .footnote.weight(.semibold) : .footnote)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                            .padding(.vertical, 5)
                            if i < rows.count - 1 { Divider() }
                        }
                    }
                    .padding(.horizontal, 10)
                    .background(Color.black.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
                case .divider:
                    Divider()
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
    }
}

/// 空对话提示放屏幕正中间
struct CenteredEmptyState: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17.0, *) {
            content.containerRelativeFrame(.vertical) { length, _ in length }
        } else {
            content.padding(.top, 260)
        }
    }
}

/// ThinkingOrbs 原版 solving（rubik）状态「正在思考」：稀疏星点球，带扭转打乱再复原。
/// 算法与 20px 预设参数源自 Jakubantalik/thinking-orbs（MIT）：
/// speed 1.95、count 0.088（latRings 15→4、lonDensity 40→12）、size 1.9
/// （rBase 0.6→1.14、rDepth 1.7→3.23、rActive 0.3→0.57），参数与安卓一致。
struct TypingDots: View {
    var waitedText: String? = nil
    @Environment(\.colorScheme) private var colorScheme
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 7) {
                TimelineView(.animation) { context in
                    Canvas { ctx, size in
                        drawOrb(ctx: ctx, size: size, t: context.date.timeIntervalSinceReferenceDate * 1.95)
                    }
                }
                .frame(width: 20, height: 20)
                TimelineView(.animation) { context in
                    let t = context.date.timeIntervalSinceReferenceDate
                    let phase = (sin(t * 2.2) + 1) / 2
                    Text("正在思考")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(LinearGradient(
                            colors: [
                                Color.gray.opacity(0.45 + 0.35 * phase),
                                Color.gray.opacity(0.95),
                                Color.gray.opacity(0.45 + 0.35 * (1 - phase)),
                            ],
                            startPoint: .leading,
                            endPoint: .trailing))
                }
            }
            if let w = waitedText, w.contains("有点慢") {
                Text(w).font(.caption2).foregroundColor(.secondary)
            }
        }
    }

    private func hashD(_ a: Double, _ b: Double) -> Double {
        let h = sin(a * 12.9898 + b * 78.233) * 43758.5453
        return h - floor(h)
    }

    private func drawOrb(ctx: GraphicsContext, size: CGSize, t: Double) {
        let side = Double(min(size.width, size.height))
        let cx = side / 2
        let cy = side / 2
        let radius = (side / 2) * 0.82
        let yaw = t * 0.55
        let tilt = 0.35 + 0.1 * sin(t * 0.9)
        let rs = pow(side / 300, 0.6)
        let st = sin(tilt)
        let ct = cos(tilt)
        let sy = sin(yaw)
        let cyw = cos(yaw)
        // rubik moves: 14 bands, scramble then palindrome solve, rest 1.2
        let moveCount = 14
        let slotDur = 0.42
        let cyc = 2 * Double(moveCount) * slotDur + 1.2
        let tc = t.truncatingRemainder(dividingBy: cyc)
        var amount = [Double](repeating: 0, count: moveCount)
        var active = -1
        if tc < 2 * Double(moveCount) * slotDur {
            let slot = Int(floor(tc / slotDur))
            let p = (tc - Double(slot) * slotDur) / slotDur
            let cl = min(1, p / 0.7)
            let ep = 1 - pow(1 - cl, 3)
            if slot < moveCount {
                for i in 0..<slot { amount[i] = 1 }
                amount[slot] = ep
                active = slot
            } else {
                let u = 2 * moveCount - 1 - slot
                for i in 0..<u { amount[i] = 1 }
                amount[u] = 1 - ep
                active = u
            }
        }
        struct Move { let axis: Int; let lo: Double; let hi: Double; let ang: Double }
        var moves: [Move] = []
        for i in 0..<moveCount {
            let axis = min(2, Int(floor(hashD(Double(i), 2.3) * 3)))
            let lo = -1.0 + 0.5 * Double(min(3, Int(floor(hashD(Double(i), 5.9) * 4))))
            let dir = hashD(Double(i), 7.7) < 0.5 ? 1.0 : -1.0
            moves.append(Move(axis: axis, lo: lo, hi: lo + 0.5, ang: dir * Double.pi / 2))
        }
        struct Dot { let x: Double; let y: Double; let z: Double; let r: Double; let white: Double }
        var dots: [Dot] = []
        let latRings = 4.0
        let lonDensity = 12.0
        for li in 0...Int(latRings) {
            let lat = -Double.pi / 2 + (Double(li) / latRings) * Double.pi
            let cosLat = cos(lat)
            let sinLat = sin(lat)
            let lonCount = max(1, Int((abs(cosLat) * lonDensity).rounded()))
            for lj in 0..<lonCount {
                let lon = (Double(lj) / Double(lonCount)) * 2 * Double.pi
                var x = cosLat * cos(lon)
                var y = sinLat
                var z = cosLat * sin(lon)
                var inActive = false
                for i in 0..<moves.count {
                    if amount[i] <= 0 { continue }
                    let mv = moves[i]
                    let coord = mv.axis == 0 ? x : (mv.axis == 1 ? y : z)
                    if coord < mv.lo || coord >= mv.hi { continue }
                    if i == active { inActive = true }
                    let a = mv.ang * amount[i]
                    let ca = cos(a)
                    let sa = sin(a)
                    if mv.axis == 0 {
                        let y2 = y * ca - z * sa
                        z = y * sa + z * ca
                        y = y2
                    } else if mv.axis == 1 {
                        let x2 = x * ca + z * sa
                        z = -x * sa + z * ca
                        x = x2
                    } else {
                        let x2 = x * ca - y * sa
                        y = x * sa + y * ca
                        x = x2
                    }
                }
                let x1 = x * cyw + z * sy
                let z1 = -x * sy + z * cyw
                let y1 = y * ct - z1 * st
                let z2 = y * st + z1 * ct
                let depth = (z2 + 1) / 2
                dots.append(Dot(
                    x: cx + x1 * radius,
                    y: cy - y1 * radius,
                    z: z2,
                    r: max(0.3, (1.14 + 3.23 * depth + (inActive ? 0.57 : 0)) * rs),
                    white: 0.62 - 0.54 * depth - (inActive ? 0.14 : 0)))
            }
        }
        dots.sort { $0.z < $1.z }
        for dot in dots {
            let w = min(1, max(0, dot.white))
            let v = colorScheme == .dark ? 1 - w : w
            let rect = CGRect(x: dot.x - dot.r, y: dot.y - dot.r, width: dot.r * 2, height: dot.r * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color(Color(white: v)))
        }
    }
}


/// 可靠选中复制：UITextView 原生选字（SwiftUI textSelection 在玻璃气泡+手势下失效）
struct SelectableTextView: UIViewRepresentable {
    let attributed: NSAttributedString
    func makeUIView(context: Context) -> UITextView {
        let v = UITextView()
        v.isEditable = false
        v.isSelectable = true
        v.isScrollEnabled = false
        v.backgroundColor = .clear
        v.textContainerInset = .zero
        v.textContainer.lineFragmentPadding = 0
        v.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return v
    }
    func updateUIView(_ v: UITextView, context: Context) {
        if v.attributedText != attributed { v.attributedText = attributed }
    }
    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UITextView, context: Context) -> CGSize? {
        let w = proposal.width ?? 300
        let size = uiView.sizeThatFits(CGSize(width: w, height: .greatestFiniteMagnitude))
        return CGSize(width: w, height: ceil(size.height))
    }
}

enum SelectableMarkdown {
    static func ns(_ s: String, base: UIFont, color: UIColor, linkColor: UIColor) -> NSAttributedString {
        let out = NSMutableAttributedString()
        for (i, rawLine) in s.components(separatedBy: "\n").enumerated() {
            if i > 0 { out.append(NSAttributedString(string: "\n")) }
            var line = rawLine
            var font = base
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("#") {
                let level = trimmed.prefix { $0 == "#" }.count
                if level <= 6 {
                    line = String(trimmed.dropFirst(level)).trimmingCharacters(in: .whitespaces)
                    font = UIFont.systemFont(ofSize: level <= 1 ? 20 : level == 2 ? 17 : 15, weight: .bold)
                }
            } else if trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") || trimmed.hasPrefix("+ ") {
                line = "• " + String(trimmed.dropFirst(2))
            } else if trimmed.hasPrefix("> ") {
                line = String(trimmed.dropFirst(2))
            }
            out.append(inline(line, font: font, color: color, linkColor: linkColor))
        }
        let para = NSMutableParagraphStyle()
        para.lineSpacing = 3
        out.addAttribute(.paragraphStyle, value: para, range: NSRange(location: 0, length: out.length))
        return out
    }

    private static func inline(_ s: String, font: UIFont, color: UIColor, linkColor: UIColor) -> NSAttributedString {
        let attr = MarkdownText.inline(s)
        let ns = NSMutableAttributedString(attributedString: NSAttributedString(attr))
        let full = NSRange(location: 0, length: ns.length)
        ns.addAttribute(.foregroundColor, value: color, range: full)
        // 按 Markdown 意图补字体：粗体/斜体/等宽
        var offset = 0
        for run in attr.runs {
            let len = String(attr[run.range].characters).utf16.count
            let range = NSRange(location: offset, length: len)
            var f = font
            if let intent = run.inlinePresentationIntent {
                if intent.contains(.code) {
                    f = UIFont.monospacedSystemFont(ofSize: font.pointSize - 1, weight: .regular)
                } else {
                    var traits: UIFontDescriptor.SymbolicTraits = []
                    if intent.contains(.stronglyEmphasized) { traits.insert(.traitBold) }
                    if intent.contains(.emphasized) { traits.insert(.traitItalic) }
                    if !traits.isEmpty, let d = font.fontDescriptor.withSymbolicTraits(traits) {
                        f = UIFont(descriptor: d, size: font.pointSize)
                    }
                }
            }
            if range.length > 0 { ns.addAttribute(.font, value: f, range: range) }
            if let link = run.link, range.length > 0 {
                ns.addAttribute(.link, value: link, range: range)
                ns.addAttribute(.foregroundColor, value: linkColor, range: range)
                ns.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
            }
            offset += len
        }
        if offset == 0 && ns.length > 0 { ns.addAttribute(.font, value: font, range: full) }
        return ns
    }
}

struct MessageRow: View, Equatable {
    static func == (a: MessageRow, b: MessageRow) -> Bool {
        a.message == b.message && a.isStreaming == b.isStreaming && a.isSpeaking == b.isSpeaking
    }
    let message: ChatMessage
    let isStreaming: Bool
    let onRegenerate: (() -> Void)?
    var onContinue: (() -> Void)? = nil
    let onDelete: () -> Void
    var isSpeaking: Bool = false
    @State private var showReasoning = false
    @State private var showSteps = false
    @State private var copied = false

    private var isUser: Bool { message.role == "user" }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                if let vf = message.videoFile {
                    VideoBubble(fileName: vf)
                }
                if let atts = message.attachments, !atts.isEmpty {
                    ForEach(atts) { a in AttachmentChip(attachment: a) }
                }
                if let imgs = message.images, !imgs.isEmpty {
                    ForEach(Array(imgs.enumerated()), id: \.offset) { _, d in
                        if let ui = UIImage(data: d) {
                            Image(uiImage: ui)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 220, maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 20))
                                .contextMenu {
                                    Button {
                                        UIImageWriteToSavedPhotosAlbum(ui, nil, nil, nil)
                                    } label: { Label("保存到相册", systemImage: "square.and.arrow.down") }
                                    ShareLink(item: Image(uiImage: ui),
                                              preview: SharePreview("图片", image: Image(uiImage: ui))) {
                                        Label("分享", systemImage: "square.and.arrow.up")
                                    }
                                }
                        }
                    }
                }
                if let r = message.reasoning, !r.isEmpty {
                    DisclosureGroup(isExpanded: $showReasoning) {
                        ScrollViewReader { rp in
                            ScrollView {
                                Text(r)
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .id("reasoning-end")
                            }
                            .frame(height: 78)
                            .onChange(of: r) { _ in
                                if isStreaming { rp.scrollTo("reasoning-end", anchor: .bottom) }
                            }
                            .onAppear {
                                if isStreaming { rp.scrollTo("reasoning-end", anchor: .bottom) }
                            }
                        }
                    } label: {
                        Label(message.content.isEmpty && isStreaming ? "思考中…" : "思考过程", systemImage: "brain")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                if let steps = message.toolSteps, !steps.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.2)) { showSteps.toggle() }
                        } label: {
                            HStack(spacing: 4) {
                                Text(isStreaming ? "正在执行 · 已 \(steps.count) 步" : "执行了 \(steps.count) 步")
                                    .font(.footnote)
                                    .foregroundColor(.secondary)
                                Image(systemName: showSteps ? "chevron.down" : "chevron.right")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                        .buttonStyle(.plain)
                        if showSteps {
                            ForEach(Array(steps.enumerated()), id: \.offset) { _, step in
                                let parts = step.split(separator: "|", maxSplits: 1).map(String.init)
                                HStack(spacing: 6) {
                                    Image(systemName: Self.stepIcon(parts.first ?? ""))
                                        .font(.caption)
                                        .foregroundColor(.teal)
                                    Text(parts.first ?? step)
                                        .font(.footnote)
                                    if parts.count > 1 {
                                        Text("\(parts[1])s")
                                            .font(.footnote)
                                            .foregroundColor(.secondary)
                                    }
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .glassSurface(cornerRadius: 999)
                            }
                        }
                    }
                }
                if isStreaming && message.content.hasPrefix("正在等回复") {
                    TypingDots(waitedText: message.content)
                } else if !message.content.isEmpty {
                    Group {
                        if isUser {
                            SelectableTextView(attributed: SelectableMarkdown.ns(
                                message.content,
                                base: UIFont.systemFont(ofSize: 17),
                                color: .white, linkColor: .white))
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .foregroundColor(.white)
                                .background(LinearGradient(colors: [Color(red: 0.25, green: 0.5, blue: 1.0),
                                                                    Color(red: 0.1, green: 0.7, blue: 0.75)],
                                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                                            in: RoundedRectangle(cornerRadius: 20))
                        } else {
                            // UITextView 原生选字复制；朗读用右下小喇叭，不挂手势抢长按
                            VStack(alignment: .trailing, spacing: 2) {
                                SelectableTextView(attributed: SelectableMarkdown.ns(
                                    message.content,
                                    base: UIFont.systemFont(ofSize: 17),
                                    color: UIColor.label, linkColor: UIColor.systemBlue))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                Button {
                                    SpeechSpeaker.shared.toggle(messageID: message.id,
                                                                text: message.content)
                                } label: {
                                    Image(systemName: isSpeaking ? "stop.circle" : "speaker.wave.2")
                                        .font(.footnote)
                                        .foregroundColor(.secondary)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                            .glassSurface(cornerRadius: 20)
                        }
                    }
                } else if isStreaming && (message.reasoning ?? "").isEmpty {
                    TypingDots()
                }
            }
            if !isUser { Spacer(minLength: 24) }
        }
    }

    static func stepIcon(_ label: String) -> String {
        if label.hasPrefix("打开链接") || label.hasPrefix("浏览网页") || label.hasPrefix("下载") { return "globe" }
        if label.hasPrefix("生成文件") { return "doc" }
        if label.hasPrefix("生成图片") { return "photo" }
        if label.hasPrefix("添加服务商") { return "plus.circle" }
        if label.hasPrefix("SSH") || label.hasPrefix("本地Linux") { return "terminal" }
        if label.hasPrefix("看当前时间") { return "clock" }
        return "wrench.and.screwdriver"
    }

    static func render(_ s: String) -> AttributedString {
        // 用户气泡是蓝底，链接不能再是蓝色：去掉链接色，改白色下划线
        var a = MarkdownText.inline(s)
        for run in a.runs where run.link != nil {
            a[run.range].link = nil
            a[run.range].underlineStyle = .single
        }
        return a
    }

    static func renderOld(_ s: String) -> AttributedString {
        let opts = AttributedString.MarkdownParsingOptions(
            allowsExtendedAttributes: false,
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible)
        return (try? AttributedString(markdown: s, options: opts)) ?? AttributedString(s)
    }
}


// MARK: - 添加 / 编辑服务商

struct ProviderEditView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    let provider: Provider?   // nil = 添加新的
    var onSaved: () -> Void
    @State private var name = ""
    @State private var key = ""
    @State private var baseURL = ""
    @State private var customHeaders = ""
    @State private var showKey = false

    private let presets: [(String, String)] = [
        ("OpenAI", "https://api.openai.com/v1"),
        ("DeepSeek", "https://api.deepseek.com/v1"),
        ("硅基流动", "https://api.siliconflow.cn/v1"),
        ("OpenRouter", "https://openrouter.ai/api/v1"),
        ("Groq", "https://api.groq.com/openai/v1"),
        ("Gemini", "https://generativelanguage.googleapis.com/v1beta/openai"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("给这一套起个名字，比如 DeepSeek", text: $name)
                } header: { Text("名字") }

                Section {
                    HStack(alignment: .top) {
                        Group {
                            if showKey {
                                TextEditor(text: $key)
                                    .frame(minHeight: 44)
                            } else {
                                SecureField("sk-...", text: $key)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        Button { showKey.toggle() } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                    }
                } header: { Text("API Key（sk）") } footer: {
                    Text("可以填多把：一行一把，或用逗号隔开。一把余额不足/被限流时，App 自动换下一把重试，并记住上次能用的那把。点眼睛可以看和编辑多把。")
                }

                Section {
                    TextField("https://api.openai.com/v1", text: $baseURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } header: { Text("接口地址") }

                Section {
                    ZStack(alignment: .topLeading) {
                        if customHeaders.isEmpty {
                            Text("比如 X-Api-Key: abc123")
                                .foregroundColor(.secondary.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $customHeaders)
                            .frame(minHeight: 60)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                } header: { Text("自定义请求头（可不填）") } footer: {
                    Text("每行一个，格式「名字: 值」。个别中转站要求带特殊请求头时才填，普通中转不用填。")
                }
            }
            .navigationTitle(provider == nil ? "添加服务商" : "编辑服务商")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let p = provider {
                            settings.updateProvider(p, name: name.trimmed,
                                                    baseURL: baseURL.trimmed, key: key.trimmed,
                                                    customHeaders: customHeaders)
                        } else {
                            _ = settings.addProvider(name: name.trimmed,
                                                     baseURL: baseURL.trimmed, key: key.trimmed,
                                                     customHeaders: customHeaders)
                        }
                        onSaved()
                        dismiss()
                    }
                }
            }
            .onAppear {
                if let p = provider {
                    name = p.name
                    baseURL = p.baseURL
                    key = settings.key(for: p)
                    customHeaders = p.customHeaders ?? ""
                    // 多把 sk 时直接展开多行框，免得单行密码框把换行弄丢
                    if APIClient.parseKeys(key).count > 1 { showKey = true }
                }
            }
        }
    }
}


// MARK: - 说明

struct HelpView: View {
    var body: some View {
        Form {
                Section {
                    Text("点右上角齿轮进设置 → 添加服务商，填名字、sk（API Key）、接口地址，保存。再选聊天模型：点「获取模型列表」从列表里选，或手填模型名。回到聊天页就能聊了。")
                } header: {
                    Text("第一次使用")
                }
                Section {
                    Text("可以存多套 sk。设置里点一套就切换，聊天页右上角也能切。点铅笔编辑名字、sk 和接口地址，左滑可以删。接口地址填中转站域名就行，App 会自动补全。只支持 Responses 接口的中转（比如给 Codex 用的那种）也能直接填，App 会自动识别切换，不用另外选。")
                } header: {
                    Text("服务商")
                }
                Section {
                    Text("一套服务商可以填多把 sk：一行一把，或用逗号隔开（编辑服务商时点眼睛展开输入框）。一把余额不足、被限流或不对时，App 自动换下一把重试，并记住上次能用的那把。个别中转站要求特殊请求头的，在编辑服务商的「自定义请求头」里填，每行一个「名字: 值」，普通中转不用填。")
                } header: {
                    Text("多把 sk 轮换")
                }
                Section {
                    Text("设置 → 配置导入导出：点「导出配置」把全部服务商（含 sk）复制成一段文本，千万不要发给别人；换手机时在新手机点「导入配置」粘贴进去，同名的自动覆盖更新。")
                } header: {
                    Text("配置导入导出")
                }
                Section {
                    Text("回复是流式的，思考过程可以点开看。长按文字可以选中复制，自己发的也能选；长按助手回复可以朗读、复制全文。点输入框旁边的麦克风可以语音输入，说完再点一下停止。退出聊天页面不会中断回复，回来就能看到。键盘开着时点一下聊天背景，键盘自动收起。")
                } header: {
                    Text("聊天")
                }
                Section {
                    Text("新对话页面有助手预设（翻译官、写作助手、编程助手等），点一个，这个对话就按那个角色聊，再点一次取消。设置 → 助手预设里可以自己新增、删除助手。")
                } header: {
                    Text("助手预设")
                }
                Section {
                    Text("聊天里发「记住：我叫大王」，App 就把这句话存进长期记忆，以后每个对话都记得。设置 → 长期记忆里可以开关、手动添加和删除。记忆只存在这台手机里。")
                } header: {
                    Text("长期记忆")
                }
                Section {
                    Text("设置 → SSH → 添加服务器：填名字（随便起，比如「云电脑」）、地址（IP 或域名，不要带 http://）、端口（默认 22）、用户名和密码，保存后点它选为当前服务器。点「打开终端」就能连上逐行敲命令，cd 切换目录会记住，常用命令有快捷按钮。想让 AI 帮你操作服务器（比如「看看云电脑还开着吗」「重启一下那个服务」），聊天里直接说就行，AI 默认就能用，不用另外开开关。密码只存在这台手机的钥匙串里，不进导出配置，也不会发给模型。连不上时先确认：服务器开着、SSH 服务开着、端口和密码没填错、手机代理没挡。")
                } header: {
                    Text("SSH 连服务器")
                }
                Section {
                    Text("设置 → 本地Linux → 安装Linux环境，手机里就多一个 Alpine Linux，不用联网下载系统（已内置，首次点开解压几秒）。点「打开Linux终端」逐行敲命令，cd 切换目录会记住，常用命令有快捷按钮。装软件用 apk，比如 apk add python3 装 Python、apk add git 装 Git。文件建议放 /workspace，删掉Linux环境也不会丢；想重来就点「删除Linux环境」再重新安装（装过的软件会没）。想让 AI 帮你干活（比如「用 Python 算一下这个表」「把这个文件转个格式」），聊天里直接说就行，AI 默认就能用，不用另外开开关。速度是模拟出来的，比真电脑慢，装大软件、跑大程序要有点耐心；一条命令在终端里最多跑 60 秒，超时会停掉。")
                } header: {
                    Text("本地Linux")
                }
                Section {
                    Text("点输入框左边的 + ：发照片让 AI 看图；发视频会截取画面给 AI 看，自己发的视频点开能播放；发文件可以读文本、PDF、Word、Excel、PPT 里的文字。想要文件直接打字说「给我一个 Excel」「生成一个 Word 文档」，App 会把内容打包成真文件发给你，点文件卡片就能分享保存。复杂任务它会自己一步步做：打开链接、下载文件、整理成 Excel 一气呵成，每一步会显示成小胶囊（带用时），做完给你结果（模型不支持工具时自动退回普通聊天；云电脑本地慢速模型会自动少带历史、链接先抓，只跑一轮，免得等太久）。")
                } header: {
                    Text("发图片、视频、文件")
                }
                Section {
                    Text("直接把链接发给 AI，App 会先打开网页把内容读给它，再回答你。需要提取码的下载页只能读到页面信息，下不了文件。")
                } header: {
                    Text("打开链接")
                }
                Section {
                    Text("不用点按钮，直接打字说「生成一张图片：粉色的小猪」，App 自动在所有服务商里找能生图的模型。生成好的图片长按可以保存到相册和分享。sk 生不了图时 App 会自动换免费图源给你弄一张，不会让你空手。")
                } header: {
                    Text("生成图片")
                }
                Section {
                    Text("直接打字说「生成一个视频：海边日落」，App 自动在所有服务商里找能生视频的模型。想指定规格写在话里，比如「横屏，15 秒」，不写默认竖屏 10 秒。附一张图再说生成视频，那张图会作首帧。生成好的视频点开播放，可以保存和分享。没有可用视频模型时，App 会直接回复「没有可用的视频模型」。")
                } header: {
                    Text("生成视频")
                }
                Section {
                    Text("设置 → 高级里填，比如「回我问题的时候记得叫我大王」。这是最高优先级指令，每一轮都会提醒模型遵守。")
                } header: {
                    Text("系统提示词")
                }
                Section {
                    Text("自动：模型自己决定；不思考：最快；低/中/高：想得越久答得越细；拉满：想最久。模型不一定都认这个设置，不认就没效果。")
                } header: {
                    Text("思考强度")
                }
                Section {
                    Text("主页从左往右划进设置。长按对话可以改名、删除。打开旧对话会自动停在最新消息。")
                } header: {
                    Text("对话管理")
                }
                Section {
                    Text("App 会把错误说成人话：sk 不对、余额不足、地址或模型名写错、太频繁、服务器忙、网络断开（开了代理时先关代理或把接口域名设直连试试）。")
                } header: {
                    Text("报错怎么办")
                }
                Section {
                    Text("本 App 以 GPLv3 开源，源码在 github.com/jiajiaxiang2691/jijian-ai。本地Linux 用的是 iSH-ARM64（GPLv3，github.com/OpenMinis/ish-arm64）和 Alpine Linux；SSH 用 Citadel（MIT），解压用 ZIPFoundation（MIT）。完整清单见仓库里的 THIRD_PARTY_LICENSES.md。")
                } header: {
                    Text("开源协议")
                }
                Section {
                    Text("设置 → 关于：点「反馈」提交问题，写清怎么复现；点「分享」把下载链接发给朋友。")
                } header: {
                    Text("反馈与分享")
                }
        }
        .scrollContentBackground(.hidden)
        .background { AppBackdrop() }
        .navigationTitle("说明")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Settings view

struct SettingsView: View {
    var onClearAll: (() -> Void)?
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    @State private var models: [String] = []
    @State private var loadingModels = false
    @State private var testing = false
    @State private var status: String?
    @State private var showKey = false
    @State private var confirmClear = false
    @State private var editingProvider: Provider?
    @State private var addingProvider = false
    @State private var showImportConfig = false
    @State private var editingSSH: SSHServer?
    @State private var addingSSH = false
    @State private var configStatus: String?

    private var videoProviderBinding: Binding<UUID?> {
        Binding(get: { settings.videoProviderID },
                set: { settings.videoProviderID = $0; models = settings.videoProvider.models })
    }
    private var imageProviderBinding: Binding<UUID?> {
        Binding(get: { settings.imageProviderID },
                set: { settings.imageProviderID = $0 })
    }
    private var imageModelBinding: Binding<String> {
        Binding(get: { settings.imageProvider.imageModel ?? "" },
                set: { settings.setImageModel($0, for: settings.imageProvider) })
    }
    private var videoModelBinding: Binding<String> {
        Binding(get: { settings.videoProvider.videoModel ?? "" },
                set: { settings.setVideoModel($0, for: settings.videoProvider) })
    }

    private var nameBinding: Binding<String> {
        Binding(get: { settings.active.name },
                set: { var p = settings.active; p.name = $0; settings.active = p })
    }

    private let presets: [(String, String)] = [
        ("OpenAI", "https://api.openai.com/v1"),
        ("DeepSeek", "https://api.deepseek.com/v1"),
        ("硅基流动", "https://api.siliconflow.cn/v1"),
        ("OpenRouter", "https://openrouter.ai/api/v1"),
        ("Groq", "https://api.groq.com/openai/v1"),
        ("Gemini", "https://generativelanguage.googleapis.com/v1beta/openai"),
    ]


    @ViewBuilder
    private func settingsEntry<Dest: View>(_ title: String, _ subtitle: String,
                                           _ icon: String,
                                           @ViewBuilder destination: () -> Dest) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title3)
                    .foregroundColor(.accentColor)
                    .frame(width: 28)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    Text(subtitle).font(.caption).foregroundColor(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    @ViewBuilder
    private func subForm<Content: View>(_ title: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        Form { content() }
            .scrollContentBackground(.hidden)
            .background { AppBackdrop() }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var modelSection: some View {
        Section {
            ForEach(settings.providers) { p in
                Button {
                    settings.activeID = p.id
                    models = p.models
                    status = nil
                } label: {
                    HStack {
                        Image(systemName: p.id == settings.activeID ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(p.id == settings.activeID ? .accentColor : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(p.name).foregroundColor(.primary)
                            Text("\(p.model.isEmpty ? "未选模型" : p.model) · \(APIClient.normalize(p.baseURL))")
                                .font(.caption).foregroundColor(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button { editingProvider = p } label: {
                            Image(systemName: "pencil").foregroundColor(.accentColor)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .onDelete { offsets in
                for i in offsets { settings.deleteProvider(settings.providers[i]) }
                models = settings.savedModels
            }
            Button {
                addingProvider = true
            } label: {
                Label("添加服务商", systemImage: "plus.circle")
            }
            TextField("模型名，比如 gpt-4o-mini", text: $settings.model)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Button {
                Task { await fetchModels() }
            } label: {
                HStack {
                    Text("获取模型列表")
                    if loadingModels { Spacer(); ProgressView() }
                }
            }
            if !models.isEmpty {
                NavigationLink("从列表选（\(models.count) 个）") {
                    ModelPickerView(models: models, selected: $settings.model)
                }
            }
            Button {
                Task { await test() }
            } label: {
                HStack {
                    Text("测试连接")
                    if testing { Spacer(); ProgressView() }
                }
            }
            if let s = status {
                Text(s).font(.footnote).textSelection(.enabled)
            }
        } header: {
            Text("模型")
        }
    }

    @ViewBuilder private var advancedSection: some View {
        Section {
            ZStack(alignment: .topLeading) {
                if settings.systemPrompt.isEmpty {
                    Text("系统提示词（可不填）")
                        .foregroundColor(.secondary.opacity(0.6))
                        .padding(.top, 8)
                        .padding(.leading, 4)
                }
                TextEditor(text: $settings.systemPrompt)
                    .frame(minHeight: 80)
            }
            Picker("思考强度", selection: $settings.reasoningEffort) {
                Text("自动（模型默认）").tag("auto")
                Text("不思考（最快）").tag("none")
                Text("低").tag("low")
                Text("中").tag("medium")
                Text("高").tag("high")
                Text("拉满").tag("max")
            }
            NavigationLink {
                PresetManageView()
            } label: {
                Label("助手预设", systemImage: "person.crop.circle")
            }
            NavigationLink {
                MemoryManageView()
            } label: {
                HStack {
                    Label("长期记忆", systemImage: "brain")
                    Spacer()
                    Text(settings.memoryEnabled
                         ? "\(settings.memories.count) 条"
                         : "已关闭")
                        .foregroundColor(.secondary)
                }
            }
        } header: {
            Text("高级")
        }
    }

    @ViewBuilder private var sshSection: some View {
        Section {
            if settings.sshServers.isEmpty {
                Text("还没有服务器。点下面添加，填你云电脑或服务器的地址、端口、用户名和密码，就能在手机上连它，也能让 AI 帮你操作。")
                    .font(.footnote).foregroundColor(.secondary)
            }
            ForEach(settings.sshServers) { server in
                Button {
                    settings.activeSSHID = server.id
                } label: {
                    HStack {
                        Image(systemName: server.id == settings.activeSSHServer?.id ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(server.id == settings.activeSSHServer?.id ? .accentColor : .secondary)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(server.name).foregroundColor(.primary)
                            Text("\(server.username)@\(server.host):\(server.port)")
                                .font(.caption).foregroundColor(.secondary).lineLimit(1)
                        }
                        Spacer()
                        Button { editingSSH = server } label: {
                            Image(systemName: "pencil").foregroundColor(.accentColor)
                        }
                        .buttonStyle(.borderless)
                    }
                }
            }
            .onDelete { offsets in
                for i in offsets { settings.deleteSSHServer(settings.sshServers[i]) }
            }
            Button {
                addingSSH = true
            } label: {
                Label("添加服务器", systemImage: "plus.circle")
            }
            if let server = settings.activeSSHServer {
                NavigationLink {
                    SSHTerminalView(server: server)
                } label: {
                    Label("打开终端（\(server.name)）", systemImage: "terminal")
                }
            }
        } header: {
            Text("SSH")
        } footer: {
            Text("点一台服务器选为当前服务器，左滑删除。聊天时 AI 默认就能在当前服务器上执行命令，你也可以打开终端自己敲。密码只存在这台手机的钥匙串里，不进导出配置。")
        }
    }

    @ViewBuilder private var dataSection: some View {
        Section {
            Button {
                let text = settings.exportProvidersText()
                UIPasteboard.general.string = text
                configStatus = text.isEmpty
                    ? "导出失败，再试一次。"
                    : "已复制全部 \(settings.providers.count) 套服务商配置到剪贴板。里面有你的 sk，千万不要发给别人；换手机时在新手机粘贴导入就行。"
            } label: {
                Label("导出配置（复制）", systemImage: "doc.on.doc")
            }
            Button {
                showImportConfig = true
            } label: {
                Label("导入配置（粘贴）", systemImage: "square.and.arrow.down")
            }
            if let s = configStatus {
                Text(s).font(.footnote).foregroundColor(.secondary)
            }
            if onClearAll != nil {
                Button("清空所有对话", role: .destructive) { confirmClear = true }
            }
        } header: {
            Text("数据")
        }
    }

    @ViewBuilder private var aboutSection: some View {
        Section {
            NavigationLink {
                HelpView()
            } label: {
                Label("说明", systemImage: "book").foregroundStyle(.blue)
            }
            Link(destination: URL(string: "https://github.com/jiajiaxiang2691/jijian-ai/issues/new")!) {
                Label("反馈", systemImage: "ladybug")
            }
            ShareLink(item: URL(string: "https://github.com/jiajiaxiang2691/jijian-ai/releases/latest")!) {
                Label("分享", systemImage: "square.and.arrow.up")
            }
            HStack {
                Text("版本")
                Spacer()
                Text(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "")
                    .foregroundColor(.secondary)
            }
        } header: {
            Text("关于") }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    settingsEntry("模型", "服务商 · 聊天模型", "cpu") { subForm("模型") { modelSection } }
                    settingsEntry("高级", "系统提示词 · 思考强度 · 预设 · 记忆", "slider.horizontal.3") { subForm("高级") { advancedSection } }
                    settingsEntry("SSH", "服务器 · 终端", "network") { subForm("SSH") { sshSection } }
                    settingsEntry("本地Linux", "安装 · 终端", "terminal") { subForm("本地Linux") { LinuxSettingsSection() } }
                    settingsEntry("数据", "导入导出 · 清空对话", "externaldrive") { subForm("数据") { dataSection } }
                    settingsEntry("关于", "说明 · 反馈 · 分享 · 版本", "info.circle") { subForm("关于") { aboutSection } }
                }
            }
            .scrollContentBackground(.hidden)
            .background { AppBackdrop() }
            .sheet(isPresented: $addingProvider) {
                ProviderEditView(provider: nil) { models = []; status = nil }
            }
            .sheet(item: $editingProvider) { p in
                ProviderEditView(provider: p) { models = settings.savedModels; status = nil }
            }
            .sheet(isPresented: $addingSSH) {
                SSHServerEditView(server: nil)
            }
            .sheet(item: $editingSSH) { server in
                SSHServerEditView(server: server)
            }
            .sheet(isPresented: $showImportConfig) {
                ImportConfigView { count in
                    models = settings.savedModels
                    configStatus = "导入成功，共 \(count) 套服务商（同名的已覆盖更新）。"
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
            .confirmationDialog("确定清空所有对话？", isPresented: $confirmClear, titleVisibility: .visible) {
                Button("清空", role: .destructive) { onClearAll?() }
            }
            .onAppear { models = settings.savedModels }
        }
    }

    private func fetchModels() async {
        guard !settings.trimmedKey.isEmpty else { status = "先填 sk"; return }
        loadingModels = true
        defer { loadingModels = false }
        do {
            let list = try await APIClient(baseURL: settings.baseURL, apiKey: settings.apiKey, customHeaders: settings.active.customHeaders ?? "").listModels()
            models = list
            settings.savedModels = list
            if settings.model.trimmed.isEmpty, let first = list.first { settings.model = first }
            status = "拿到 \(list.count) 个模型"
        } catch {
            status = "获取失败：" + friendlyError(error)
        }
    }

    private func test() async {
        guard settings.isReady else { status = "先填 sk 和模型名"; return }
        testing = true
        defer { testing = false }
        var reply = ""
        do {
            let client = APIClient(baseURL: settings.baseURL, apiKey: settings.apiKey, customHeaders: settings.active.customHeaders ?? "")
            for try await ev in client.stream(model: settings.model.trimmed,
                                               messages: [["role": "user", "content": "只回复两个字：通了"]],
                                               temperature: nil) {
                if case .content(let s) = ev { reply += s }
            }
            status = "✅ 能用，模型回复：" + String(reply.prefix(100))
        } catch {
            status = "❌ " + friendlyError(error)
        }
    }
}

// MARK: - 导入配置 / 助手预设 / 长期记忆

struct ImportConfigView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    var onImported: (Int) -> Void
    @State private var text = ""
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ZStack(alignment: .topLeading) {
                        if text.isEmpty {
                            Text("把导出的配置文本粘贴到这里")
                                .foregroundColor(.secondary.opacity(0.6))
                                .padding(.top, 8)
                                .padding(.leading, 4)
                        }
                        TextEditor(text: $text)
                            .frame(minHeight: 220)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    Button("从剪贴板粘贴") {
                        text = UIPasteboard.general.string ?? ""
                        if text.isEmpty { errorText = "剪贴板里没有文字，先去复制导出的配置。" }
                    }
                } footer: {
                    Text("同名的服务商会被覆盖更新，没有的会新增。配置里有 sk，只粘贴你自己导出的。")
                }
                if let e = errorText {
                    Section { Text(e).font(.footnote).foregroundColor(.red) }
                }
            }
            .scrollContentBackground(.hidden)
            .background { AppBackdrop() }
            .navigationTitle("导入配置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("导入") {
                        do {
                            let count = try settings.importProvidersText(text)
                            onImported(count)
                            dismiss()
                        } catch {
                            errorText = friendlyError(error)
                        }
                    }
                }
            }
        }
    }
}

struct PresetManageView: View {
    @EnvironmentObject var settings: AppSettings
    @State private var newName = ""
    @State private var newPrompt = ""

    var body: some View {
        Form {
            Section {
                ForEach(AssistantPreset.builtins) { p in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(p.name)
                        Text(p.prompt).font(.caption).foregroundColor(.secondary)
                    }
                }
            } header: {
                Text("内置助手（在新对话页面点选）")
            }
            Section {
                if settings.customPresets.isEmpty {
                    Text("还没有自己加的助手，在下面添加。")
                        .font(.footnote).foregroundColor(.secondary)
                }
                ForEach(settings.customPresets) { p in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(p.name)
                        Text(p.prompt).font(.caption).foregroundColor(.secondary)
                    }
                }
                .onDelete { offsets in
                    for i in offsets { settings.deletePreset(settings.customPresets[i]) }
                }
            } header: {
                Text("我加的助手（左滑删除）")
            }
            Section {
                TextField("助手名字，比如 酒店文案", text: $newName)
                ZStack(alignment: .topLeading) {
                    if newPrompt.isEmpty {
                        Text("这个助手要怎么说话、做什么")
                            .foregroundColor(.secondary.opacity(0.6))
                            .padding(.top, 8)
                            .padding(.leading, 4)
                    }
                    TextEditor(text: $newPrompt).frame(minHeight: 80)
                }
                Button("添加助手") {
                    settings.addPreset(name: newName, prompt: newPrompt)
                    newName = ""
                    newPrompt = ""
                }
                .disabled(newName.trimmed.isEmpty || newPrompt.trimmed.isEmpty)
            } header: {
                Text("新增助手")
            }
        }
        .scrollContentBackground(.hidden)
        .background { AppBackdrop() }
        .navigationTitle("助手预设")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MemoryManageView: View {
    @EnvironmentObject var settings: AppSettings
    @State private var newMemory = ""

    var body: some View {
        Form {
            Section {
                Toggle("启用长期记忆", isOn: $settings.memoryEnabled)
            } footer: {
                Text("开启后，每轮聊天都会把下面的记忆告诉模型。记忆只存在这台手机里，不上传。聊天里发「记住：……」也能自动存一条。")
            }
            Section {
                if settings.memories.isEmpty {
                    Text("还没有记忆。在下面手动添加，或在聊天里发「记住：我叫大王」。")
                        .font(.footnote).foregroundColor(.secondary)
                }
                ForEach(settings.memories, id: \.self) { m in
                    Text(m)
                }
                .onDelete { offsets in
                    for i in offsets { settings.deleteMemory(settings.memories[i]) }
                }
            } header: {
                Text("已记住的（\(settings.memories.count) 条，左滑删除）")
            }
            Section {
                TextField("比如：我住在北京，喜欢简短回答", text: $newMemory)
                Button("添加记忆") {
                    settings.addMemory(newMemory)
                    newMemory = ""
                }
                .disabled(newMemory.trimmed.isEmpty)
            } header: {
                Text("手动添加")
            }
        }
        .scrollContentBackground(.hidden)
        .background { AppBackdrop() }
        .navigationTitle("长期记忆")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ModelPickerView: View {
    let models: [String]
    @Binding var selected: String
    @State private var query = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            ForEach(models.filter { query.isEmpty || $0.localizedCaseInsensitiveContains(query) }, id: \.self) { m in
                Button {
                    selected = m
                    dismiss()
                } label: {
                    HStack {
                        Text(m).foregroundColor(.primary)
                        Spacer()
                        if m == selected { Image(systemName: "checkmark") }
                    }
                }
            }
        }
        .searchable(text: $query)
        .navigationTitle("选择模型")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - SSH 服务器编辑 / 终端

struct SSHServerEditView: View {
    @EnvironmentObject var settings: AppSettings
    @Environment(\.dismiss) private var dismiss
    var server: SSHServer?
    @State private var name = ""
    @State private var host = ""
    @State private var portText = "22"
    @State private var username = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var errorText: String?

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("名字，比如 云电脑", text: $name)
                    TextField("地址，IP 或域名", text: $host)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                    TextField("端口，默认 22", text: $portText)
                        .keyboardType(.numberPad)
                    TextField("用户名，比如 root / Admin", text: $username)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    HStack {
                        if showPassword {
                            TextField("密码", text: $password)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("密码", text: $password)
                        }
                        Button {
                            showPassword.toggle()
                        } label: {
                            Image(systemName: showPassword ? "eye.slash" : "eye")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.borderless)
                    }
                } footer: {
                    Text("密码只存在这台手机的钥匙串里，不进导出配置，也不会发给模型。服务器只许密钥登录、不让用密码的话，这里连不上。")
                }
                if let e = errorText {
                    Section { Text(e).font(.footnote).foregroundColor(.red) }
                }
            }
            .scrollContentBackground(.hidden)
            .background { AppBackdrop() }
            .navigationTitle(server == nil ? "添加服务器" : "编辑服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                }
            }
            .onAppear {
                if let server {
                    name = server.name
                    host = server.host
                    portText = "\(server.port)"
                    username = server.username
                    password = settings.sshPassword(for: server)
                }
            }
        }
    }

    private func save() {
        let h = host.trimmed
        let u = username.trimmed
        guard !h.isEmpty else { errorText = "地址还没填，填服务器的 IP 或域名。"; return }
        guard !u.isEmpty else { errorText = "用户名还没填。"; return }
        guard let port = Int(portText.trimmed), (1...65535).contains(port) else {
            errorText = "端口不对，填 1 到 65535 的数字，一般是 22。"
            return
        }
        var s = server ?? SSHServer(name: "", host: h, port: port, username: u)
        s.name = name.trimmed.isEmpty ? h : name.trimmed
        s.host = h
        s.port = port
        s.username = u
        settings.saveSSHServer(s, password: password)
        dismiss()
    }
}

/// SSH 终端：逐行输入命令执行，输出滚动显示。cd 目录在会话内记住（Linux 服务器）。
struct SSHTerminalView: View {
    @EnvironmentObject var settings: AppSettings
    let server: SSHServer
    @State private var client: SSHClient?
    @State private var status = "未连接"
    @State private var output = ""
    @State private var input = ""
    @State private var busy = false
    @State private var cwd: String?
    @State private var history: [String] = []

    private var connected: Bool { client != nil }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle()
                    .fill(connected ? Color.green : Color.gray)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(server.username)@\(server.host):\(server.port)")
                        .font(.footnote).lineLimit(1)
                    Text(cwd.map { "\(status) · \($0)" } ?? status)
                        .font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer()
                if busy { ProgressView() }
                Button(connected ? "断开" : "连接") {
                    if connected { disconnect() } else { connect() }
                }
                .glassButton()
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            ScrollViewReader { proxy in
                ScrollView {
                    Text(output.isEmpty ? "连上后在这里敲命令，一行一条。cd 切换目录会记住；clear 清屏。" : output)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                    Color.clear.frame(height: 1).id("sshBottom")
                }
                .onChange(of: output) { _ in
                    withAnimation { proxy.scrollTo("sshBottom", anchor: .bottom) }
                }
            }
            .background(Color.black.opacity(0.85))
            .foregroundColor(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["ls -la", "pwd", "whoami", "df -h", "free -m", "uptime", "ps aux | head"], id: \.self) { cmd in
                        Button(cmd) { run(cmd) }
                            .font(.footnote)
                            .glassButton()
                            .disabled(!connected || busy)
                    }
                    if let last = history.last {
                        Button("↑ \(last)") { input = last }
                            .font(.footnote)
                            .glassButton()
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }

            HStack(spacing: 8) {
                Text("$").font(.system(.body, design: .monospaced)).foregroundColor(.secondary)
                TextField("输入命令", text: $input)
                    .font(.system(.body, design: .monospaced))
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.send)
                    .onSubmit { submit() }
                Button("发送") { submit() }
                    .glassProminentButton()
                    .disabled(!connected || busy || input.trimmed.isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .background { AppBackdrop() }
        .navigationTitle("终端 · \(server.name)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { if !connected && !busy { connect() } }
        .onDisappear { disconnect() }
    }

    private func append(_ text: String) {
        output += text.hasSuffix("\n") || text.isEmpty ? text : text + "\n"
        if output.count > 60000 { output = String(output.suffix(60000)) }
    }

    private func connect() {
        guard !busy else { return }
        busy = true
        status = "连接中…"
        let password = settings.sshPassword(for: server)
        Task { @MainActor in
            do {
                let c = try await SSHRunner.connect(server: server, password: password)
                client = c
                status = "已连接"
                append("已连上 \(server.name)（\(server.username)@\(server.host):\(server.port)）")
                // 探一下是不是 Linux 风格 shell，是的话记住当前目录，cd 才好用
                if let pwd = try? await SSHRunner.run(c, command: "pwd", timeout: 10) {
                    let dir = pwd.trimmed
                    if dir.hasPrefix("/") { cwd = dir }
                }
            } catch {
                status = "连接失败"
                append(friendlyError(error))
            }
            busy = false
        }
    }

    private func disconnect() {
        let c = client
        client = nil
        cwd = nil
        status = "未连接"
        Task { await SSHRunner.close(c) }
    }

    private func submit() {
        let cmd = input.trimmed
        guard !cmd.isEmpty else { return }
        input = ""
        run(cmd)
    }

    private func run(_ raw: String) {
        let cmd = raw.trimmed
        guard connected, !busy, !cmd.isEmpty, let client else { return }
        history.append(cmd)
        append("$ \(cmd)")
        if cmd == "clear" { output = ""; return }
        if cmd == "exit" || cmd == "断开" { disconnect(); append("已断开。"); return }
        busy = true
        Task { @MainActor in
            do {
                if cwd != nil, cmd == "cd" || cmd.hasPrefix("cd ") {
                    // cd 单独处理：切过去并确认新目录，后面的命令都带上它
                    let target = cmd == "cd" ? "~" : String(cmd.dropFirst(3)).trimmed
                    let quoted = "'" + target.replacingOccurrences(of: "'", with: "'\\''") + "'"
                    let base = cwd.map { "cd '\($0)' && " } ?? ""
                    let out = try await SSHRunner.run(client, command: "\(base)cd \(quoted) && pwd")
                    let dir = out.trimmed.components(separatedBy: "\n").last?.trimmed ?? ""
                    if dir.hasPrefix("/") {
                        cwd = dir
                    } else {
                        append(out.isEmpty ? "目录没切过去，看看路径对不对。" : out)
                    }
                } else {
                    let full = cwd.map { "cd '\($0)' && \(cmd)" } ?? cmd
                    let out = try await SSHRunner.run(client, command: full)
                    if !out.isEmpty { append(out) }
                }
            } catch {
                append(friendlyError(error))
                if error is SSHRunner.TimeoutError {
                    // 超时已把连接关掉，避免半死连接
                    self.client = nil
                    cwd = nil
                    status = "已断开（超时）"
                }
            }
            busy = false
        }
    }
}
