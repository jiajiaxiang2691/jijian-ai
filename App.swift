import SwiftUI
import PhotosUI
import Security
import UIKit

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
    var date = Date()

    var apiPayload: [String: Any] {
        if role == "user", let imgs = images, !imgs.isEmpty {
            var parts: [[String: Any]] = []
            if !content.isEmpty { parts.append(["type": "text", "text": content]) }
            for d in imgs {
                parts.append(["type": "image_url",
                              "image_url": ["url": "data:image/jpeg;base64," + d.base64EncodedString()]])
            }
            return ["role": role, "content": parts]
        }
        return ["role": role, "content": content]
    }
}

struct Conversation: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String = "新对话"
    var messages: [ChatMessage] = []
    var updated = Date()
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

final class AppSettings: ObservableObject {
    private let d = UserDefaults.standard

    @Published var apiKey: String { didSet { Keychain.set(apiKey, for: "apiKey") } }
    @Published var baseURL: String { didSet { d.set(baseURL, forKey: "baseURL") } }
    @Published var model: String { didSet { d.set(model, forKey: "model") } }
    @Published var systemPrompt: String { didSet { d.set(systemPrompt, forKey: "systemPrompt") } }
    @Published var useTemperature: Bool { didSet { d.set(useTemperature, forKey: "useTemperature") } }
    @Published var temperature: Double { didSet { d.set(temperature, forKey: "temperature") } }
    @Published var savedModels: [String] { didSet { d.set(savedModels, forKey: "savedModels") } }

    init() {
        apiKey = Keychain.get("apiKey") ?? ""
        baseURL = d.string(forKey: "baseURL") ?? "https://api.openai.com/v1"
        model = d.string(forKey: "model") ?? ""
        systemPrompt = d.string(forKey: "systemPrompt") ?? ""
        useTemperature = d.bool(forKey: "useTemperature")
        temperature = (d.object(forKey: "temperature") as? Double) ?? 0.7
        savedModels = d.stringArray(forKey: "savedModels") ?? []
    }

    var trimmedKey: String { apiKey.trimmingCharacters(in: .whitespacesAndNewlines) }
    var isReady: Bool { !trimmedKey.isEmpty && !model.trimmingCharacters(in: .whitespaces).isEmpty }
}

// MARK: - API

struct APIError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

enum StreamEvent {
    case content(String)
    case reasoning(String)
}

struct APIClient {
    let baseURL: String
    let apiKey: String

    static func normalize(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        while s.hasSuffix("/") { s.removeLast() }
        for suffix in ["/chat/completions", "/models"] where s.hasSuffix(suffix) {
            s.removeLast(suffix.count)
        }
        while s.hasSuffix("/") { s.removeLast() }
        if !s.lowercased().hasPrefix("http") { s = "https://" + s }
        if let u = URL(string: s), u.path.isEmpty || u.path == "/" { s += "/v1" }
        return s
    }

    private func makeRequest(_ path: String, method: String = "GET") throws -> URLRequest {
        guard let url = URL(string: Self.normalize(baseURL) + path) else {
            throw APIError(message: "接口地址格式不对")
        }
        var r = URLRequest(url: url)
        r.httpMethod = method
        r.setValue("Bearer \(apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.timeoutInterval = 180
        return r
    }

    static func errorText(_ data: Data) -> String {
        if let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            if let e = obj["error"] as? [String: Any], let m = e["message"] as? String { return m }
            if let m = obj["message"] as? String { return m }
            if let e = obj["error"] as? String { return e }
            if let m = obj["msg"] as? String { return m }
        }
        let s = String(data: data.prefix(600), encoding: .utf8) ?? ""
        return s.isEmpty ? "没有返回内容" : s
    }

    func listModels() async throws -> [String] {
        let (data, resp) = try await URLSession.shared.data(for: try makeRequest("/models"))
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            throw APIError(message: "HTTP \(h.statusCode)：" + Self.errorText(data))
        }
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arr = obj["data"] as? [[String: Any]] else {
            throw APIError(message: "模型列表格式看不懂：" + Self.errorText(data))
        }
        return arr.compactMap { $0["id"] as? String }.sorted()
    }

    func stream(model: String, messages: [[String: Any]], temperature: Double?) -> AsyncThrowingStream<StreamEvent, Error> {
        let client = self
        return AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var r = try client.makeRequest("/chat/completions", method: "POST")
                    r.setValue("text/event-stream", forHTTPHeaderField: "Accept")
                    var body: [String: Any] = ["model": model, "messages": messages, "stream": true]
                    if let t = temperature { body["temperature"] = t }
                    r.httpBody = try JSONSerialization.data(withJSONObject: body)

                    let (bytes, resp) = try await URLSession.shared.bytes(for: r)
                    if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
                        var data = Data()
                        for try await b in bytes {
                            data.append(b)
                            if data.count > 20000 { break }
                        }
                        throw APIError(message: "HTTP \(h.statusCode)：" + APIClient.errorText(data))
                    }

                    var gotAny = false
                    var raw = ""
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
                        guard let choices = obj["choices"] as? [[String: Any]], let first = choices.first else { continue }
                        let delta = (first["delta"] as? [String: Any]) ?? (first["message"] as? [String: Any]) ?? [:]
                        if let rc = (delta["reasoning_content"] as? String) ?? (delta["reasoning"] as? String), !rc.isEmpty {
                            gotAny = true
                            continuation.yield(.reasoning(rc))
                        }
                        if let c = delta["content"] as? String, !c.isEmpty {
                            gotAny = true
                            continuation.yield(.content(c))
                        }
                    }

                    // 有些中转不支持流式，直接返回整段 JSON
                    if !gotAny {
                        let d = Data(raw.utf8)
                        if let obj = try? JSONSerialization.jsonObject(with: d) as? [String: Any],
                           let choices = obj["choices"] as? [[String: Any]],
                           let msg = choices.first?["message"] as? [String: Any] {
                            if let rc = msg["reasoning_content"] as? String, !rc.isEmpty { continuation.yield(.reasoning(rc)) }
                            if let c = msg["content"] as? String { continuation.yield(.content(c)) }
                        } else if !raw.isEmpty {
                            throw APIError(message: APIClient.errorText(d))
                        } else {
                            throw APIError(message: "接口没有返回任何内容，检查一下模型名对不对")
                        }
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

// MARK: - Store

@MainActor
final class ChatStore: ObservableObject {
    @Published var conversations: [Conversation] = []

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

// MARK: - Conversation list

struct ContentView: View {
    @EnvironmentObject var store: ChatStore
    @EnvironmentObject var settings: AppSettings
    @State private var path: [UUID] = []
    @State private var showSettings = false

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
                }
                .onDelete { store.delete(at: $0) }
            }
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
    @State private var streamTask: Task<Void, Never>?
    @State private var errorText: String?
    @State private var showSettings = false

    private var conversation: Conversation? {
        store.conversations.first { $0.id == conversationID }
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        if (conversation?.messages ?? []).isEmpty {
                            VStack(spacing: 8) {
                                Text("有什么想问的？").font(.title3.weight(.semibold))
                                Text("当前模型：\(settings.model.isEmpty ? "未设置" : settings.model)")
                                    .font(.footnote).foregroundColor(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.top, 80)
                        }
                        let msgs = conversation?.messages ?? []
                        ForEach(msgs) { m in
                            MessageRow(
                                message: m,
                                isStreaming: streamTask != nil && m.id == msgs.last?.id,
                                onRegenerate: regenAction(for: m, last: msgs.last?.id),
                                onDelete: { deleteMessage(m.id) }
                            )
                            .id(m.id)
                        }
                        if let e = errorText {
                            VStack(alignment: .leading, spacing: 8) {
                                Label("出错了", systemImage: "exclamationmark.triangle.fill")
                                    .foregroundColor(.red)
                                Text(e).font(.footnote).textSelection(.enabled)
                                Button("重试") { errorText = nil; generate() }
                                    .buttonStyle(.bordered)
                            }
                            .padding(12)
                            .background(Color.red.opacity(0.08))
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        Color.clear.frame(height: 1).id("bottom")
                    }
                    .padding()
                }
                .scrollDismissesKeyboard(.interactively)
                .onChange(of: conversation?.messages.last?.content) { _ in
                    proxy.scrollTo("bottom", anchor: .bottom)
                }
                .onChange(of: conversation?.messages.count) { _ in
                    withAnimation { proxy.scrollTo("bottom", anchor: .bottom) }
                }
                .onAppear { proxy.scrollTo("bottom", anchor: .bottom) }
            }
            Divider()
            inputBar
        }
        .navigationTitle(conversation?.title ?? "对话")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showSettings = true } label: { Image(systemName: "slider.horizontal.3") }
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView(onClearAll: nil) }
        .onChange(of: pickerItems) { items in
            Task { await loadImages(items) }
        }
    }

    private var inputBar: some View {
        VStack(spacing: 6) {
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
                PhotosPicker(selection: $pickerItems, maxSelectionCount: 4, matching: .images) {
                    Image(systemName: "photo.on.rectangle")
                        .font(.title3)
                        .padding(.bottom, 8)
                }
                TextField("发消息…", text: $input, axis: .vertical)
                    .lineLimit(1...6)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.secondarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                if streamTask != nil {
                    Button { streamTask?.cancel() } label: {
                        Image(systemName: "stop.circle.fill").font(.system(size: 32))
                    }
                } else {
                    Button { send() } label: {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 32))
                    }
                    .disabled(input.trimmed.isEmpty && images.isEmpty)
                }
            }
            .padding(.horizontal, 10)
        }
        .padding(.vertical, 8)
    }

    private func loadImages(_ items: [PhotosPickerItem]) async {
        guard !items.isEmpty else { return }
        var out: [Data] = []
        for it in items {
            if let d = try? await it.loadTransferable(type: Data.self),
               let ui = UIImage(data: d),
               let j = ui.downscaled(maxSide: 1536).jpegData(compressionQuality: 0.8) {
                out.append(j)
            }
        }
        images = out
    }

    private func send() {
        let text = input.trimmed
        guard !text.isEmpty || !images.isEmpty else { return }
        guard settings.isReady else { showSettings = true; return }
        guard let idx = store.index(of: conversationID) else { return }
        errorText = nil
        let msg = ChatMessage(role: "user", content: text, images: images.isEmpty ? nil : images)
        store.conversations[idx].messages.append(msg)
        if store.conversations[idx].title == "新对话" {
            store.conversations[idx].title = text.isEmpty ? "图片对话" : String(text.prefix(20))
        }
        input = ""
        images = []
        pickerItems = []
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

    private func generate() {
        guard streamTask == nil, let idx = store.index(of: conversationID) else { return }
        var history: [[String: Any]] = []
        if !settings.systemPrompt.trimmed.isEmpty {
            history.append(["role": "system", "content": settings.systemPrompt])
        }
        for m in store.conversations[idx].messages where !(m.role == "assistant" && m.content.isEmpty) {
            history.append(m.apiPayload)
        }
        guard !history.isEmpty else { return }

        let reply = ChatMessage(role: "assistant", content: "")
        let replyID = reply.id
        store.conversations[idx].messages.append(reply)

        let client = APIClient(baseURL: settings.baseURL, apiKey: settings.trimmedKey)
        let model = settings.model.trimmed
        let temp: Double? = settings.useTemperature ? settings.temperature : nil

        streamTask = Task {
            do {
                for try await ev in client.stream(model: model, messages: history, temperature: temp) {
                    updateMessage(replyID) { m in
                        switch ev {
                        case .content(let s): m.content += s
                        case .reasoning(let s): m.reasoning = (m.reasoning ?? "") + s
                        }
                    }
                }
            } catch is CancellationError {
            } catch let e as URLError where e.code == .cancelled {
            } catch {
                errorText = error.localizedDescription
            }
            if let i = store.index(of: conversationID),
               let j = store.conversations[i].messages.firstIndex(where: { $0.id == replyID }) {
                let m = store.conversations[i].messages[j]
                if m.content.isEmpty && (m.reasoning ?? "").isEmpty {
                    store.conversations[i].messages.remove(at: j)
                }
                store.conversations[i].updated = Date()
            }
            store.save()
            streamTask = nil
        }
    }
}

struct MessageRow: View {
    let message: ChatMessage
    let isStreaming: Bool
    let onRegenerate: (() -> Void)?
    let onDelete: () -> Void
    @State private var showReasoning = false

    private var isUser: Bool { message.role == "user" }

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 6) {
                if let imgs = message.images, !imgs.isEmpty {
                    ForEach(Array(imgs.enumerated()), id: \.offset) { _, d in
                        if let ui = UIImage(data: d) {
                            Image(uiImage: ui)
                                .resizable()
                                .scaledToFit()
                                .frame(maxWidth: 220, maxHeight: 220)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }
                }
                if let r = message.reasoning, !r.isEmpty {
                    DisclosureGroup(isExpanded: $showReasoning) {
                        Text(r)
                            .font(.footnote)
                            .foregroundColor(.secondary)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    } label: {
                        Label(message.content.isEmpty && isStreaming ? "思考中…" : "思考过程", systemImage: "brain")
                            .font(.footnote)
                            .foregroundColor(.secondary)
                    }
                }
                if !message.content.isEmpty {
                    Text(Self.render(message.content))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .foregroundColor(isUser ? .white : .primary)
                        .background(isUser ? Color.accentColor : Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                        .contextMenu {
                            Button {
                                UIPasteboard.general.string = message.content
                            } label: { Label("复制", systemImage: "doc.on.doc") }
                            if let regen = onRegenerate {
                                Button { regen() } label: { Label("重新生成", systemImage: "arrow.clockwise") }
                            }
                            Button(role: .destructive) { onDelete() } label: { Label("删除", systemImage: "trash") }
                        }
                } else if isStreaming && (message.reasoning ?? "").isEmpty {
                    ProgressView().padding(10)
                }
            }
            if !isUser { Spacer(minLength: 24) }
        }
    }

    static func render(_ s: String) -> AttributedString {
        let opts = AttributedString.MarkdownParsingOptions(
            allowsExtendedAttributes: false,
            interpretedSyntax: .inlineOnlyPreservingWhitespace,
            failurePolicy: .returnPartiallyParsedIfPossible)
        return (try? AttributedString(markdown: s, options: opts)) ?? AttributedString(s)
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
                    HStack {
                        Group {
                            if showKey {
                                TextField("sk-...", text: $settings.apiKey)
                            } else {
                                SecureField("sk-...", text: $settings.apiKey)
                            }
                        }
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        Button { showKey.toggle() } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                        }
                        .buttonStyle(.borderless)
                    }
                    Button("从剪贴板粘贴") {
                        if let s = UIPasteboard.general.string { settings.apiKey = s.trimmed }
                    }
                } header: {
                    Text("API Key（sk）")
                } footer: {
                    Text("只保存在这台手机的钥匙串里。")
                }

                Section {
                    TextField("https://api.openai.com/v1", text: $settings.baseURL)
                        .keyboardType(.URL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(presets, id: \.0) { p in
                                Button(p.0) { settings.baseURL = p.1 }
                                    .buttonStyle(.bordered)
                                    .font(.caption)
                            }
                        }
                    }
                } header: {
                    Text("接口地址")
                } footer: {
                    Text("支持所有 OpenAI 兼容接口（中转站一般填域名就行）。实际请求：\(APIClient.normalize(settings.baseURL))/chat/completions")
                }

                Section {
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
                } header: {
                    Text("模型")
                }

                Section {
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
                }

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
                    Toggle("自定义温度", isOn: $settings.useTemperature)
                    if settings.useTemperature {
                        HStack {
                            Slider(value: $settings.temperature, in: 0...2, step: 0.1)
                            Text(String(format: "%.1f", settings.temperature))
                                .monospacedDigit()
                                .frame(width: 36)
                        }
                    }
                } header: {
                    Text("高级")
                }

                if onClearAll != nil {
                    Section {
                        Button("清空所有对话", role: .destructive) { confirmClear = true }
                    }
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
            let list = try await APIClient(baseURL: settings.baseURL, apiKey: settings.trimmedKey).listModels()
            models = list
            settings.savedModels = list
            if settings.model.trimmed.isEmpty, let first = list.first { settings.model = first }
            status = "拿到 \(list.count) 个模型"
        } catch {
            status = "获取失败：" + error.localizedDescription
        }
    }

    private func test() async {
        guard settings.isReady else { status = "先填 sk 和模型名"; return }
        testing = true
        defer { testing = false }
        var reply = ""
        do {
            let client = APIClient(baseURL: settings.baseURL, apiKey: settings.trimmedKey)
            for try await ev in client.stream(model: settings.model.trimmed,
                                               messages: [["role": "user", "content": "只回复两个字：通了"]],
                                               temperature: nil) {
                if case .content(let s) = ev { reply += s }
            }
            status = "✅ 能用，模型回复：" + String(reply.prefix(100))
        } catch {
            status = "❌ " + error.localizedDescription
        }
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
