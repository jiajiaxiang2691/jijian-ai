//
//  LinuxSandbox.swift
//  极简AI 本地Linux（iSH-ARM64 + Alpine，GPLv3，见 THIRD_PARTY_LICENSES.md）
//
//  管理 rootfs 安装（首次解压到 Documents）、内核 boot（一次常驻）、
//  命令串行执行、Linux 终端页、设置页「本地Linux」区。
//  /workspace bind mount 到 Documents/linux-workspace，删环境不删它。
//

import SwiftUI
import ZIPFoundation

final class LinuxSandbox: ObservableObject {
    static let shared = LinuxSandbox()

    enum State: Equatable {
        case notInstalled
        case installing(String)
        case ready
        case failed(String)
    }

    @Published private(set) var state: State = .notInstalled
    @Published private(set) var installedSizeText: String = ""

    private var booted = false
    private var workspaceMounted = false
    /// 命令串行队列：终端和 AI 工具共用，一次只跑一条
    private let execQueue = DispatchQueue(label: "com.jiajiaxiang.skchat.linux.exec")

    private init() {}

    // MARK: 路径

    private var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    /// fakefs 根目录（data/ + meta.db）
    var rootfsURL: URL { documents.appendingPathComponent("alpine-rootfs") }
    /// guest /workspace 对应的手机目录
    var workspaceURL: URL { documents.appendingPathComponent("linux-workspace") }

    var isInstalled: Bool {
        FileManager.default.fileExists(atPath: rootfsURL.appendingPathComponent("meta.db").path)
            && FileManager.default.fileExists(atPath: rootfsURL.appendingPathComponent("data/bin/sh").path)
    }
    var isReady: Bool { state == .ready }

    @MainActor
    func refreshState() {
        if case .installing = state { return }
        if isInstalled {
            if state != .ready { state = .ready }
            updateSizeText()
        } else if state == .ready || state == .notInstalled {
            state = .notInstalled
            installedSizeText = ""
        }
    }

    private func updateSizeText() {
        let url = rootfsURL
        Task.detached(priority: .utility) {
            var total: Int64 = 0
            if let en = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: [.fileSizeKey]) {
                for case let file as URL in en {
                    total += Int64((try? file.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
                }
            }
            let text = ByteCountFormatter.string(fromByteCount: total, countStyle: .file)
            await MainActor.run { LinuxSandbox.shared.installedSizeText = text }
        }
    }

    // MARK: 安装 / 删除

    /// 首次安装：把 App 包里的 alpine-rootfs.zip 解压到 Documents。
    /// 已安装则直接确保 boot。
    @MainActor
    func installIfNeeded() async {
        if isInstalled {
            await ensureBooted()
            return
        }
        if case .installing = state { return }
        state = .installing("正在安装Linux环境…")
        let zip = Bundle.main.url(forResource: "alpine-rootfs", withExtension: "zip")
        let docs = documents
        let rootfs = rootfsURL
        let ok: Bool = await Task.detached(priority: .userInitiated) {
            guard let zip else { return false }
            do {
                try FileManager.default.createDirectory(
                    at: docs, withIntermediateDirectories: true)
                // zip 内是 alpine-rootfs/data + meta.db，解到 Documents 正好
                try FileManager.default.unzipItem(at: zip, to: docs)
                return FileManager.default.fileExists(
                    atPath: rootfs.appendingPathComponent("meta.db").path)
            } catch {
                NSLog("LinuxSandbox: 解压 rootfs 失败 \(error)")
                return false
            }
        }.value
        if ok {
            state = .ready
            updateSizeText()
            await ensureBooted()
        } else {
            state = .failed("Linux环境没装上：安装包里没找到系统文件，或手机空间不够。删掉重装一次试试，还不行就更新App。")
        }
    }

    /// 删除 Linux 环境（rootfs）。/workspace 保留。
    /// 内核已 boot 时删了也要重启 App 才真正生效（内核只能 boot 一次）。
    @MainActor
    func deleteEnvironment() {
        try? FileManager.default.removeItem(at: rootfsURL)
        installedSizeText = ""
        state = booted
            ? .failed("Linux环境已删除。完全退出App再打开，重新点「安装Linux环境」就能装回来；/workspace 里的文件还在。")
            : .notInstalled
    }

    // MARK: Boot

    @MainActor
    func ensureBooted() async {
        guard isInstalled else { return }
        if booted {
            if state != .ready { state = .ready }
            return
        }
        let rootPath = rootfsURL.path
        let workspacePath = workspaceURL.path
        try? FileManager.default.createDirectory(
            at: workspaceURL, withIntermediateDirectories: true)
        let err: Int32 = await Task.detached(priority: .userInitiated) {
            ISHKernel.shared.boot(withRootPath: rootPath)
        }.value
        if err == 0 {
            booted = true
            if !workspaceMounted {
                let mErr = ISHKernel.shared.bindMountPath(
                    "/workspace", toHostPath: workspacePath)
                workspaceMounted = mErr == 0
                if mErr != 0 {
                    NSLog("LinuxSandbox: /workspace bind mount 失败 \(mErr)")
                }
            }
            ISHKernel.shared.refreshDns()
            state = .ready
        } else {
            state = .failed("Linux没启动起来（错误码 \(err)）。完全退出App再打开试一次；还不行就删掉Linux环境重新安装。")
        }
    }

    // MARK: 命令执行（串行）

    struct RunResult {
        var output: String
        var exitCode: Int32
        var timedOut: Bool
    }

    /// 跑一条命令，输出逐块回调（主线程）。timeout 秒超时杀进程。
    @MainActor
    func run(command: String, timeout: TimeInterval = 60,
             onOutput: ((String) -> Void)? = nil) async -> RunResult {
        await installIfNeeded()
        guard booted else {
            return RunResult(output: "Linux环境还没就绪。去设置 → 本地Linux 点「安装Linux环境」。",
                             exitCode: -1, timedOut: false)
        }
        return await withCheckedContinuation { cont in
            execQueue.async {
                let result = ISHShellExecutor.executeCommandSync(
                    command, timeout: timeout) { chunk, _ in
                    if let onOutput {
                        DispatchQueue.main.async { onOutput(chunk) }
                    }
                }
                let out = result.output ?? ""
                let errOut = result.errorOutput ?? ""
                let combined = errOut.isEmpty ? out
                    : (out.isEmpty ? errOut : out + errOut)
                cont.resume(returning: RunResult(
                    output: combined,
                    exitCode: result.exitCode,
                    timedOut: result.timedOut))
            }
        }
    }
}

// MARK: - 设置页「本地Linux」区

struct LinuxSettingsSection: View {
    @ObservedObject private var linux = LinuxSandbox.shared
    @Binding var aiEnabled: Bool
    @State private var confirmDelete = false

    var body: some View {
        Section {
            switch linux.state {
            case .notInstalled:
                Text("还没安装。点下面安装，手机里就多一个 Alpine Linux，能敲命令、装 python3/git 等工具，AI 也能用它干活。")
                    .font(.footnote).foregroundColor(.secondary)
                Button {
                    Task { await linux.installIfNeeded() }
                } label: {
                    Label("安装Linux环境", systemImage: "square.and.arrow.down")
                }
            case .installing(let text):
                HStack {
                    Text(text)
                    Spacer()
                    ProgressView()
                }
            case .ready:
                HStack {
                    Label("已安装", systemImage: "checkmark.circle.fill")
                        .foregroundColor(.green)
                    Spacer()
                    if !linux.installedSizeText.isEmpty {
                        Text("占 \(linux.installedSizeText)")
                            .foregroundColor(.secondary)
                    }
                }
                NavigationLink {
                    LinuxTerminalView()
                } label: {
                    Label("打开Linux终端", systemImage: "terminal")
                }
                Toggle("允许AI使用本地Linux", isOn: $aiEnabled)
                Button(role: .destructive) {
                    confirmDelete = true
                } label: {
                    Label("删除Linux环境", systemImage: "trash")
                }
            case .failed(let text):
                Text(text).font(.footnote).foregroundColor(.secondary)
                Button {
                    Task { await linux.installIfNeeded() }
                } label: {
                    Label("重新安装Linux环境", systemImage: "arrow.clockwise")
                }
            }
        } header: {
            Text("本地Linux")
        } footer: {
            Text("打开「允许AI使用本地Linux」后，聊天时 AI 能在这个 Linux 里执行命令、装软件、处理文件（危险操作会先问你）；关掉就只有你自己能用终端。文件放 /workspace 里，删环境也不会丢。速度是模拟出来的，比真电脑慢，装大软件要有点耐心。")
        }
        .confirmationDialog("删除Linux环境？装过的软件和系统里的文件会没，/workspace 里的文件保留。",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("删除", role: .destructive) { linux.deleteEnvironment() }
            Button("取消", role: .cancel) {}
        }
        .onAppear { linux.refreshState() }
    }
}

// MARK: - Linux 终端页（形态同 SSH 终端）

struct LinuxTerminalView: View {
    @ObservedObject private var linux = LinuxSandbox.shared
    @State private var status = "未启动"
    @State private var output = ""
    @State private var input = ""
    @State private var busy = false
    @State private var cwd = "/workspace"
    @State private var history: [String] = []

    private var ready: Bool { linux.isReady }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle()
                    .fill(ready ? Color.green : Color.gray)
                    .frame(width: 9, height: 9)
                VStack(alignment: .leading, spacing: 1) {
                    Text("本地Linux · Alpine")
                        .font(.footnote).lineLimit(1)
                    Text("\(status) · \(cwd)")
                        .font(.caption).foregroundColor(.secondary).lineLimit(1)
                }
                Spacer()
                if busy { ProgressView() }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            ScrollViewReader { proxy in
                ScrollView {
                    Text(output.isEmpty
                         ? "在这里敲 Linux 命令，一行一条。cd 切换目录会记住；clear 清屏。文件建议放 /workspace，删环境也不丢。"
                         : output)
                        .font(.system(.footnote, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                    Color.clear.frame(height: 1).id("linuxBottom")
                }
                .onChange(of: output) { _ in
                    withAnimation { proxy.scrollTo("linuxBottom", anchor: .bottom) }
                }
            }
            .background(Color.black.opacity(0.85))
            .foregroundColor(.white)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(["ls -la", "pwd", "whoami", "df -h", "free -m",
                             "uname -a", "apk --version"], id: \.self) { cmd in
                        Button(cmd) { run(cmd) }
                            .font(.footnote)
                            .glassButton()
                            .disabled(!ready || busy)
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
                    .disabled(!ready || busy || input.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .background { AppBackdrop() }
        .navigationTitle("Linux终端")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Task { @MainActor in
                status = linux.isInstalled ? "启动中…" : "安装中…"
                await linux.installIfNeeded()
                if linux.isReady {
                    status = "已就绪"
                    if output.isEmpty {
                        append("本地Linux已就绪（Alpine）。试试 uname -a，或 apk add python3 装 Python。")
                    }
                } else if case .failed(let text) = linux.state {
                    status = "没启动起来"
                    append(text)
                }
            }
        }
    }

    private func append(_ text: String) {
        output += text.hasSuffix("\n") || text.isEmpty ? text : text + "\n"
        if output.count > 60000 { output = String(output.suffix(60000)) }
    }

    private func submit() {
        let cmd = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cmd.isEmpty else { return }
        input = ""
        run(cmd)
    }

    private func run(_ raw: String) {
        let cmd = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard ready, !busy, !cmd.isEmpty else { return }
        history.append(cmd)
        append("$ \(cmd)")
        if cmd == "clear" { output = ""; return }
        busy = true
        status = "执行中…"
        Task { @MainActor in
            if cmd == "cd" || cmd.hasPrefix("cd ") {
                let target = cmd == "cd" ? "/root" : String(cmd.dropFirst(3))
                    .trimmingCharacters(in: .whitespaces)
                let quoted = "'" + target.replacingOccurrences(of: "'", with: "'\\''") + "'"
                let r = await linux.run(command: "cd '\(cwd)' && cd \(quoted) && pwd",
                                        timeout: 60)
                let dir = r.output.trimmingCharacters(in: .whitespacesAndNewlines)
                    .components(separatedBy: "\n").last?
                    .trimmingCharacters(in: .whitespaces) ?? ""
                if dir.hasPrefix("/") {
                    cwd = dir
                } else {
                    append(r.output.isEmpty ? "目录没切过去，看看路径对不对。" : r.output)
                }
            } else {
                let full = "cd '\(cwd)' && \(cmd)"
                let r = await linux.run(command: full, timeout: 60) { chunk in
                    append(chunk)
                }
                if r.timedOut {
                    append("这条命令跑了 60 秒还没完，已停掉。装大软件或跑长任务时，把命令拆小一点，或先在聊天里让 AI 分步做。")
                } else if r.exitCode != 0 && r.output.isEmpty {
                    append("命令没跑成（退出码 \(r.exitCode)）。")
                }
            }
            busy = false
            status = "已就绪"
        }
    }
}
