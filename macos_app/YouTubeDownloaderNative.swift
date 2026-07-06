import AppKit
import Foundation
import SwiftUI

#if !SNAPSHOT_APP
@main
struct YouTubeDownloaderNativeApp: App {
    @StateObject private var vm = DownloadViewModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(vm)
                .frame(minWidth: 860, minHeight: 700)
        }
        .defaultSize(width: 1160, height: 900)
        .commands {
            CommandGroup(after: .pasteboard) {
                Button("ダウンロード開始") { vm.startDownload() }
                    .keyboardShortcut(.return, modifiers: .command)
                    .disabled(vm.isRunning)
                Button("キャンセル") { vm.cancelDownload() }
                    .keyboardShortcut(".", modifiers: .command)
                    .disabled(!vm.isRunning)
            }
            CommandGroup(replacing: .appInfo) {
                Button("YouTube Download Studio について") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationVersion: "1.3",
                        .version: "",
                        .credits: NSAttributedString(string: "by YUKI KONDO")
                    ])
                }
            }
        }
    }
}
#endif

struct ContentView: View {
    @EnvironmentObject var vm: DownloadViewModel

    private var inputsDisabled: Bool {
        vm.isRunning || vm.isUpdatingDependencies
    }

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                header
                dependencyStrip
                if vm.showDependencyWarning {
                    dependencyWarningBanner
                }
                sourceSection
                settingsSection
                actionSection
                if vm.showCompletionActions {
                    completionSection
                }
                logSection
                    .frame(maxHeight: .infinity)
                footer
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
    }

    private var header: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 30, weight: .semibold))
                .foregroundStyle(Color.accentColor)

            VStack(alignment: .leading, spacing: 3) {
                Text("YouTube Download Studio")
                    .font(.system(size: 30, weight: .bold))
                Text("YouTube 動画・音声をバッチダウンロード")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()

            VStack(alignment: .trailing, spacing: 5) {
                StatusPill(label: vm.statusLabel, tint: vm.statusTint)
                Text(vm.statusSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var dependencyStrip: some View {
        NativeCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    DependencyChip(
                        name: "yt-dlp",
                        status: vm.ytDlpStatus,
                        hint: vm.ytDlpStatus == .missing ? "ダウンロードに必須" : nil
                    )
                    DependencyChip(
                        name: "ffmpeg",
                        status: vm.ffmpegStatus,
                        hint: vm.ffmpegStatus == .missing ? "MP3変換・MP4結合に必要" : nil
                    )
                    DependencyChip(
                        name: "node / deno",
                        status: vm.jsRuntimeStatus,
                        hint: vm.jsRuntimeStatus == .missing ? "一部の形式取得に必要" : nil
                    )
                    Spacer(minLength: 8)
                    Button("再確認") { vm.refreshEnvironment() }
                        .buttonStyle(.bordered)
                        .controlSize(.regular)
                        .disabled(inputsDisabled)
                }
            }
        }
    }

    private var dependencyWarningBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 4) {
                Text("必要なコンポーネントが不足しています")
                    .font(.subheadline.weight(.semibold))
                Text(vm.dependencyWarningMessage)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .background(Color.orange.opacity(0.12))
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .stroke(Color.orange.opacity(0.35), lineWidth: 1)
        )
    }

    private var sourceSection: some View {
        NativeSection(title: "ソース URL", subtitle: "1行に1つの URL を入力") {
            TextEditor(text: $vm.urlsText)
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 120, maxHeight: 170)
                .disabled(inputsDisabled)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                        )
                )
        }
    }

    private var settingsSection: some View {
        NativeSection(title: "ダウンロード設定") {
            VStack(alignment: .leading, spacing: 10) {
                inputRow(
                    title: "保存先フォルダ",
                    placeholder: "保存先フォルダ",
                    text: $vm.outputFolder,
                    disabled: inputsDisabled
                ) {
                    vm.pickOutputFolder()
                }

                inputRow(
                    title: "Cookie ファイル（任意）",
                    placeholder: "cookies.txt のパス",
                    text: $vm.cookiesFile,
                    disabled: inputsDisabled
                ) {
                    vm.pickCookiesFile()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("最高画質")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(vm.audioOnly ? .tertiary : .secondary)

                    ViewThatFits(in: .horizontal) {
                        Picker("", selection: $vm.quality) {
                            ForEach(DownloadViewModel.qualityOptions, id: \.self) { q in
                                Text("\(q)p").tag(q)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .disabled(inputsDisabled || vm.audioOnly)

                        Picker("画質", selection: $vm.quality) {
                            ForEach(DownloadViewModel.qualityOptions, id: \.self) { q in
                                Text("\(q)p").tag(q)
                            }
                        }
                        .pickerStyle(.menu)
                        .disabled(inputsDisabled || vm.audioOnly)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if vm.audioOnly {
                        Text("音声のみモードでは画質設定は使用されません")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Toggle("音声のみ抽出（MP3）", isOn: $vm.audioOnly)
                        .toggleStyle(.switch)
                        .disabled(inputsDisabled)

                    Text("ヒント: 公開動画なら Cookie ファイルは空のままで問題ありません")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func inputRow(
        title: String,
        placeholder: String,
        text: Binding<String>,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                TextField(placeholder, text: text)
                    .textFieldStyle(.roundedBorder)
                    .disabled(disabled)
                Button("参照...", action: action)
                    .buttonStyle(.bordered)
                    .disabled(disabled)
            }
        }
    }

    private var actionSection: some View {
        NativeCard {
            HStack(spacing: 10) {
                Button(vm.isRunning ? "ダウンロード中..." : "ダウンロード") { vm.startDownload() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(inputsDisabled)

                if vm.isRunning {
                    Button("キャンセル") { vm.cancelDownload() }
                        .buttonStyle(.bordered)
                        .controlSize(.large)
                }

                Button("ログをクリア") { vm.clearLog() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .disabled(vm.isRunning)

                Spacer()

                if vm.isRunning {
                    if let progress = vm.downloadProgress {
                        ProgressView(value: progress)
                            .progressViewStyle(.linear)
                            .frame(maxWidth: 180)
                    } else {
                        ProgressView()
                            .progressViewStyle(.circular)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text("実行中")
                            .font(.caption.weight(.semibold))
                        if !vm.progressDetail.isEmpty {
                            Text(vm.progressDetail)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                }
            }
        }
    }

    private var completionSection: some View {
        NativeCard {
            HStack(spacing: 10) {
                Image(systemName: vm.lastRunFailed ? "xmark.circle.fill" : "checkmark.circle.fill")
                    .foregroundStyle(vm.lastRunFailed ? .red : .green)
                Text(vm.lastRunFailed ? "ダウンロードに失敗しました" : "ダウンロードが完了しました")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                if !vm.lastRunFailed {
                    Button("Finder で表示") { vm.showOutputInFinder() }
                        .buttonStyle(.borderedProminent)
                }
                if vm.lastRunFailed {
                    Button("再試行") { vm.startDownload() }
                        .buttonStyle(.borderedProminent)
                }
                Button("閉じる") { vm.dismissCompletionActions() }
                    .buttonStyle(.bordered)
            }
        }
    }

    private var logSection: some View {
        NativeSection(title: "実行ログ") {
            ScrollViewReader { proxy in
                ScrollView {
                    Text(vm.logs)
                        .font(.system(size: 12, weight: .regular, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                    Color.clear
                        .frame(height: 1)
                        .id("logEnd")
                }
                .frame(minHeight: 180)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
                        )
                )
                .onChange(of: vm.logs) { _ in
                    withAnimation(.easeOut(duration: 0.15)) {
                        proxy.scrollTo("logEnd", anchor: .bottom)
                    }
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Spacer()
            Text("v\(appVersion) · Developed by YUKI KONDO")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 2)
        .padding(.trailing, 4)
    }

    private var appVersion: String {
        if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
           !version.isEmpty {
            return version
        }
        return "1.3"
    }
}

struct NativeCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(12)
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
            )
    }
}

struct NativeSection<Content: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder let content: Content

    var body: some View {
        NativeCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(title)
                    .font(.headline)
                if let subtitle {
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                content
            }
        }
    }
}

struct StatusPill: View {
    let label: String
    let tint: Color

    var body: some View {
        Text(label)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(tint)
            .background(tint.opacity(0.14))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(tint.opacity(0.35), lineWidth: 1))
            .accessibilityLabel("ステータス: \(label)")
    }
}

enum DependencyStatus {
    case ready
    case missing
    case checking

    var label: String {
        switch self {
        case .ready: "利用可能"
        case .missing: "未検出"
        case .checking: "確認中"
        }
    }

    var color: Color {
        switch self {
        case .ready: .green
        case .missing: .orange
        case .checking: .yellow
        }
    }
}

struct DependencyChip: View {
    let name: String
    let status: DependencyStatus
    var hint: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 5) {
                Circle()
                    .fill(status.color)
                    .frame(width: 8, height: 8)
                Text("\(name) \(status.label)")
                    .font(.caption.weight(.medium))
            }
            if let hint, status == .missing {
                Text(hint)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color(nsColor: .separatorColor), lineWidth: 1)
        )
        .accessibilityLabel("\(name) \(status.label)")
        .accessibilityHint(hint ?? "")
    }
}

private enum BinaryLocator {
    static let ffmpegReleaseBase = "https://ffmpeg.martin-riedl.de/redirect/latest/macos"
    static let searchDirectories = ["/opt/homebrew/bin", "/usr/local/bin", "/opt/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]

    static func currentMacArch() -> String {
        var systemInfo = utsname()
        uname(&systemInfo)
        let machine = withUnsafePointer(to: &systemInfo.machine) {
            $0.withMemoryRebound(to: CChar.self, capacity: 1) {
                String(cString: $0)
            }
        }
        return machine == "arm64" ? "arm64" : "amd64"
    }

    static func applicationSupportDirectory() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("YouTubeDownloadStudio", isDirectory: true)
    }

    static func isRunnable(at path: String, arguments: [String] = ["-version"]) -> Bool {
        guard FileManager.default.isExecutableFile(atPath: path) else { return false }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }

    static func resolve(_ name: String) -> String? {
        let args = smokeTestArguments(for: name)
        for candidate in candidatePaths(for: name) {
            if isRunnable(at: candidate, arguments: args) {
                return candidate
            }
        }

        for candidate in candidatePaths(for: name) {
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    private static func smokeTestArguments(for name: String) -> [String] {
        switch name {
        case "yt-dlp", "node", "deno":
            return ["--version"]
        default:
            return ["-version"]
        }
    }

    static func resolveFfmpegLocation() -> String? {
        for directory in ffmpegDirectoryCandidates() {
            let ffmpeg = directory.appendingPathComponent("ffmpeg").path
            let ffprobe = directory.appendingPathComponent("ffprobe").path
            if isRunnable(at: ffmpeg) && isRunnable(at: ffprobe) {
                return directory.path
            }
        }
        return nil
    }

    static func ffmpegDownloadURLs(for arch: String) -> (ffmpeg: URL, ffprobe: URL) {
        (
            URL(string: "\(ffmpegReleaseBase)/\(arch)/release/ffmpeg.zip")!,
            URL(string: "\(ffmpegReleaseBase)/\(arch)/release/ffprobe.zip")!
        )
    }

    static func parseFfmpegVersion(_ output: String) -> String? {
        captureFirstGroup(pattern: "ff(?:mpeg|probe) version\\s+([^\\s]+)", in: output)
    }

    static func parseFfmpegVersionFromDownloadURL(_ url: URL) -> String? {
        for component in url.pathComponents.reversed() {
            if let version = captureFirstGroup(pattern: "(\\d+\\.\\d+(?:\\.\\d+)?)", in: component) {
                return version
            }
        }
        return nil
    }

    private static func ffmpegDirectoryCandidates() -> [URL] {
        var directories: [URL] = []
        let arch = currentMacArch()

        if let supportDir = applicationSupportDirectory() {
            directories.append(supportDir.appendingPathComponent("bin").appendingPathComponent(arch, isDirectory: true))
            directories.append(supportDir.appendingPathComponent("bin", isDirectory: true))
        }

        if let resourceURL = Bundle.main.resourceURL {
            directories.append(resourceURL.appendingPathComponent("bin").appendingPathComponent(arch, isDirectory: true))
            directories.append(resourceURL.appendingPathComponent("bin", isDirectory: true))
        }

        let envPath = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let envDirs = envPath.split(separator: ":").map(String.init)
        for dir in (envDirs + searchDirectories).uniqued() {
            directories.append(URL(fileURLWithPath: dir, isDirectory: true))
        }

        return directories
    }

    private static func candidatePaths(for name: String) -> [String] {
        var paths: [String] = []
        let arch = currentMacArch()

        if let supportDir = applicationSupportDirectory() {
            paths.append(supportDir.appendingPathComponent("bin").appendingPathComponent(name).path)
            paths.append(supportDir.appendingPathComponent("bin").appendingPathComponent(arch).appendingPathComponent(name).path)
        }

        if let resourceURL = Bundle.main.resourceURL {
            paths.append(resourceURL.appendingPathComponent("bin").appendingPathComponent(name).path)
            paths.append(resourceURL.appendingPathComponent("bin").appendingPathComponent(arch).appendingPathComponent(name).path)
        }

        let envPath = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let envDirs = envPath.split(separator: ":").map(String.init)
        for dir in (envDirs + searchDirectories).uniqued() {
            paths.append(URL(fileURLWithPath: dir).appendingPathComponent(name).path)
        }

        return paths
    }

    private static func captureFirstGroup(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[valueRange])
    }
}

@MainActor
final class DownloadViewModel: ObservableObject {
    static let qualityOptions = [2160, 1440, 1080, 720, 480, 360]

    @Published var urlsText = ""
    @Published var outputFolder = "~/Downloads"
    @Published var quality = 1080
    @Published var audioOnly = false
    @Published var cookiesFile = ""
    @Published var logs = "準備完了\n"
    @Published var isRunning = false
    @Published var isUpdatingDependencies = false
    @Published var statusLabel = "準備完了"
    @Published var statusTint = Color(red: 0.35, green: 0.46, blue: 0.64)
    @Published var downloadProgress: Double?
    @Published var progressDetail = ""
    @Published var showCompletionActions = false
    @Published var lastRunFailed = false

    @Published var hasYtDlp = false
    @Published var hasFfmpeg = false
    @Published var hasJsRuntime = false
    @Published var ytDlpStatus: DependencyStatus = .checking
    @Published var ffmpegStatus: DependencyStatus = .checking
    @Published var jsRuntimeStatus: DependencyStatus = .checking

    private var currentProcess: Process?
    private var wasCancelled = false

    var statusSubtitle: String {
        if isUpdatingDependencies {
            return "依存関係を確認中..."
        }
        if isRunning {
            return progressDetail.isEmpty ? "yt-dlp を実行中" : progressDetail
        }
        if showCompletionActions && !lastRunFailed {
            return "保存先フォルダを確認できます"
        }
        return "ダウンロードを開始できます"
    }

    var showDependencyWarning: Bool {
        !isUpdatingDependencies && (!hasYtDlp || !hasFfmpeg)
    }

    var dependencyWarningMessage: String {
        var messages: [String] = []
        if !hasYtDlp {
            messages.append("yt-dlp が見つかりません。初回起動時はインターネット接続が必要です。")
        }
        if !hasFfmpeg {
            if audioOnly {
                messages.append("ffmpeg がないため MP3 変換ができません（音声ファイルのみ保存されます）。")
            } else {
                messages.append("ffmpeg がないため MP4 結合ができません（利用可能な単一形式のみ保存されます）。")
            }
        }
        if !hasJsRuntime {
            messages.append("node / deno がないため、一部の動画形式が取得できない場合があります。")
        }
        return messages.joined(separator: " ")
    }

    init() {
        refreshEnvironment()
        #if !SNAPSHOT_APP
        runStartupDependencyUpdate()
        #endif
    }

    private func runStartupDependencyUpdate() {
        isUpdatingDependencies = true
        ytDlpStatus = .checking
        ffmpegStatus = .checking
        jsRuntimeStatus = .checking

        Task.detached { [weak self] in
            guard let self else { return }
            let result = await BinaryAutoUpdater.shared.updateIfNeeded()
            await MainActor.run {
                for line in result.logs {
                    self.append(line)
                }
                self.isUpdatingDependencies = false
                self.refreshEnvironment()
            }
        }
    }

    func refreshEnvironment() {
        hasYtDlp = BinaryLocator.resolve("yt-dlp") != nil
        hasFfmpeg = BinaryLocator.resolveFfmpegLocation() != nil
        hasJsRuntime = BinaryLocator.resolve("node") != nil || BinaryLocator.resolve("deno") != nil

        if isUpdatingDependencies {
            ytDlpStatus = .checking
            ffmpegStatus = .checking
            jsRuntimeStatus = .checking
        } else {
            ytDlpStatus = hasYtDlp ? .ready : .missing
            ffmpegStatus = hasFfmpeg ? .ready : .missing
            jsRuntimeStatus = hasJsRuntime ? .ready : .missing
        }
    }

    func dismissCompletionActions() {
        showCompletionActions = false
        lastRunFailed = false
    }

    func showOutputInFinder() {
        let path = expandPath(outputFolder)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: path)
    }

    func cancelDownload() {
        guard isRunning, let process = currentProcess else { return }
        wasCancelled = true
        process.terminate()
    }

    private func presentAlert(title: String, message: String) {
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.alertStyle = .warning
        alert.runModal()
    }

    func pickOutputFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: expandPath(outputFolder))
        if panel.runModal() == .OK, let url = panel.url {
            outputFolder = url.path
        }
    }

    func pickCookiesFile() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            cookiesFile = url.path
        }
    }

    func clearLog() {
        guard !isRunning else { return }
        logs = ""
        append("準備完了")
        statusLabel = "準備完了"
        statusTint = Color(red: 0.35, green: 0.46, blue: 0.64)
        dismissCompletionActions()
    }

    func startDownload() {
        if isRunning { return }

        dismissCompletionActions()

        let urls = urlsText
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !urls.isEmpty else {
            append("[ERROR] URL を1件以上入力してください")
            statusLabel = "入力エラー"
            statusTint = .orange
            presentAlert(title: "入力エラー", message: "YouTube の URL を1件以上入力してください。")
            return
        }

        guard let ytDlpBin = BinaryLocator.resolve("yt-dlp") else {
            append("[ERROR] yt-dlp が見つかりません。初回起動時はインターネット接続が必要です")
            append("[INFO] 解決しない場合: brew install yt-dlp ffmpeg")
            statusLabel = "依存関係不足"
            statusTint = .orange
            presentAlert(
                title: "yt-dlp が見つかりません",
                message: "初回起動時はインターネット接続が必要です。しばらく待ってから「再確認」を押してください。"
            )
            return
        }

        do {
            try FileManager.default.createDirectory(atPath: expandPath(outputFolder), withIntermediateDirectories: true)
        } catch {
            append("[ERROR] 保存先フォルダを作成できません: \(error.localizedDescription)")
            statusLabel = "フォルダエラー"
            statusTint = .red
            presentAlert(title: "フォルダエラー", message: "保存先フォルダを作成できませんでした。")
            return
        }

        let ffmpegLocation = BinaryLocator.resolveFfmpegLocation()
        let hasFfmpegPair = ffmpegLocation != nil

        if !hasFfmpegPair {
            append("[WARN] ffmpeg / ffprobe が見つかりません。MP3 変換と MP4 結合は制限されます")
        }
        if !hasJsRuntime {
            append("[WARN] node / deno が見つかりません。一部の形式が取得できない場合があります")
        }

        isRunning = true
        wasCancelled = false
        lastRunFailed = false
        downloadProgress = nil
        progressDetail = "開始中..."
        statusLabel = "ダウンロード中"
        statusTint = Color(red: 0.32, green: 0.45, blue: 0.71)
        append("=== 開始 ===")

        var commonArgs: [String] = [
            "--newline",
            "--no-playlist",
            "--no-update",
            "-o", "\(expandPath(outputFolder))/%(title)s.%(ext)s"
        ]

        if let cookies = optionalPath(cookiesFile) {
            commonArgs += ["--cookies", cookies]
        }

        if hasFfmpegPair, let ffmpegLocation {
            commonArgs += ["--ffmpeg-location", ffmpegLocation]
        }

        var formatArgs: [String] = []
        if audioOnly {
            if hasFfmpegPair {
                formatArgs += [
                    "-f", "bestaudio/best",
                    "-x",
                    "--audio-format", "mp3",
                    "--audio-quality", "192K"
                ]
            } else {
                formatArgs += ["-f", "bestaudio[ext=m4a]/bestaudio/best"]
            }
        } else {
            if hasFfmpegPair {
                formatArgs += [
                    "-f",
                    "bestvideo[height<=\(quality)][ext=mp4]+bestaudio[ext=m4a]/best[height<=\(quality)][ext=mp4]/best[height<=\(quality)]/best",
                    "--merge-output-format", "mp4"
                ]
            } else {
                formatArgs += ["-f", "best[height<=\(quality)][ext=mp4]/best[height<=\(quality)]/best"]
            }
        }

        let primaryArgs = commonArgs + formatArgs + urls
        let fallbackArgs = commonArgs
            + ["--extractor-args", "youtube:player_client=android,web"]
            + formatArgs
            + urls

        runProcess(
            executable: ytDlpBin,
            arguments: primaryArgs,
            fallbackArguments: fallbackArgs,
            requestedQuality: quality,
            audioOnly: audioOnly
        )
    }

    private func runProcess(
        executable: String,
        arguments: [String],
        fallbackArguments: [String]? = nil,
        requestedQuality: Int,
        audioOnly: Bool
    ) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        var env = ProcessInfo.processInfo.environment
        let knownPaths = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        let currentPath = env["PATH"] ?? ""
        let combined = (knownPaths + currentPath.split(separator: ":").map(String.init)).uniqued().joined(separator: ":")
        env["PATH"] = combined
        process.environment = env

        let output = Pipe()
        process.standardOutput = output
        process.standardError = output
        let outputCapture = OutputCapture()
        let hasFallback = fallbackArguments != nil

        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            guard let self else { return }
            let data = handle.availableData
            guard !data.isEmpty, let text = String(data: data, encoding: .utf8) else { return }
            outputCapture.append(text)
            Task { @MainActor in
                self.append(text.trimmingCharacters(in: .newlines))
            }
        }

        process.terminationHandler = { [weak self] proc in
            guard let self else { return }
            output.fileHandleForReading.readabilityHandler = nil
            Task { @MainActor in
                let outputText = outputCapture.snapshot()
                if self.wasCancelled {
                    self.append("=== キャンセル ===")
                    self.statusLabel = "キャンセル"
                    self.statusTint = .orange
                    self.lastRunFailed = false
                    self.showCompletionActions = false
                } else if proc.terminationStatus == 0 {
                    self.append("=== 完了 ===")
                    if !audioOnly,
                       requestedQuality > 360,
                       outputText.contains("Downloading 1 format(s): 18") {
                        self.append("[WARN] この動画は 360p のみ取得できました。yt-dlp の更新または Cookie ファイルの利用を検討してください。")
                    }
                    self.statusLabel = "完了"
                    self.statusTint = .green
                    self.lastRunFailed = false
                    self.showCompletionActions = true
                } else {
                    let shouldRetry403 = hasFallback && outputText.contains("HTTP Error 403")
                    if shouldRetry403, let fallbackArguments {
                        self.append("[WARN] YouTube が 403 を返しました。互換モードで再試行します（画質が制限される場合があります）")
                        self.currentProcess = nil
                        self.runProcess(
                            executable: executable,
                            arguments: fallbackArguments,
                            fallbackArguments: nil,
                            requestedQuality: requestedQuality,
                            audioOnly: audioOnly
                        )
                        return
                    }
                    self.append("[ERROR] 処理が終了コード \(proc.terminationStatus) で失敗しました")
                    self.statusLabel = "失敗"
                    self.statusTint = .red
                    self.lastRunFailed = true
                    self.showCompletionActions = true
                }
                self.isRunning = false
                self.currentProcess = nil
                self.wasCancelled = false
                self.downloadProgress = nil
                self.progressDetail = ""
            }
        }

        do {
            try process.run()
            currentProcess = process
        } catch {
            isRunning = false
            append("[ERROR] yt-dlp を起動できません: \(error.localizedDescription)")
            statusLabel = "起動エラー"
            statusTint = .red
            presentAlert(title: "起動エラー", message: "yt-dlp を起動できませんでした。")
        }
    }

    private func append(_ message: String) {
        if message.isEmpty { return }
        logs += message
        if !message.hasSuffix("\n") {
            logs += "\n"
        }
        updateProgress(from: message)
    }

    private func updateProgress(from message: String) {
        if let percent = Self.extractDownloadPercent(from: message) {
            downloadProgress = percent / 100.0
            progressDetail = String(format: "ダウンロード %.1f%%", percent)
            return
        }

        if message.contains("[ExtractAudio]") {
            progressDetail = "音声を変換中..."
            downloadProgress = nil
            return
        }

        if message.contains("[Merger]") || message.contains("Merging") {
            progressDetail = "ファイルを結合中..."
            downloadProgress = nil
            return
        }

        if message.hasPrefix("[download]") && message.contains("100%") {
            downloadProgress = 1.0
            progressDetail = "ダウンロード 100%"
        }
    }

    private static func extractDownloadPercent(from message: String) -> Double? {
        guard message.contains("[download]") else { return nil }
        guard let regex = try? NSRegularExpression(pattern: #"(\d+(?:\.\d+)?)\%"#) else { return nil }
        let range = NSRange(message.startIndex..<message.endIndex, in: message)
        guard let match = regex.firstMatch(in: message, options: [], range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: message),
              let value = Double(message[valueRange]) else {
            return nil
        }
        return value
    }

    private func optionalPath(_ path: String) -> String? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        return expandPath(trimmed)
    }

    private func expandPath(_ path: String) -> String {
        NSString(string: path).expandingTildeInPath
    }
}

private actor BinaryAutoUpdater {
    static let shared = BinaryAutoUpdater()

    struct UpdateResult {
        let logs: [String]
    }

    private struct State: Codable {
        var lastCheckedAt: Date
    }

    private let fileManager = FileManager.default
    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 120
        config.waitsForConnectivity = false
        config.httpAdditionalHeaders = ["User-Agent": "YouTubeDownloadStudio/1.0"]
        return URLSession(configuration: config)
    }()

    func updateIfNeeded() async -> UpdateResult {
        guard let supportDir = supportDirectory() else {
            return UpdateResult(logs: ["[WARN] Could not resolve Application Support directory for dependency updates"]) 
        }

        do {
            try fileManager.createDirectory(at: binDirectory(supportDir), withIntermediateDirectories: true)
        } catch {
            return UpdateResult(logs: ["[WARN] Failed to prepare dependency directory: \(error.localizedDescription)"])
        }

        if !shouldCheck(stateFile: stateFileURL(supportDir)) {
            if BinaryLocator.resolveFfmpegLocation() == nil {
                do {
                    let ffmpegMessages = try await updateFfmpegPairIfNeeded(supportDir: supportDir)
                    return UpdateResult(logs: ffmpegMessages)
                } catch {
                    return UpdateResult(logs: ["[WARN] ffmpeg update failed: \(error.localizedDescription)"])
                }
            }
            return UpdateResult(logs: [])
        }

        var logs: [String] = []

        do {
            if let message = try await updateYtDlpIfNeeded(supportDir: supportDir) {
                logs.append(message)
            }
        } catch {
            logs.append("[WARN] yt-dlp update failed: \(error.localizedDescription)")
        }

        do {
            let ffmpegMessages = try await updateFfmpegPairIfNeeded(supportDir: supportDir)
            logs.append(contentsOf: ffmpegMessages)
        } catch {
            logs.append("[WARN] ffmpeg update failed: \(error.localizedDescription)")
        }

        saveState(stateFile: stateFileURL(supportDir))
        return UpdateResult(logs: logs)
    }

    private func supportDirectory() -> URL? {
        fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("YouTubeDownloadStudio", isDirectory: true)
    }

    private func binDirectory(_ supportDir: URL) -> URL {
        supportDir.appendingPathComponent("bin", isDirectory: true)
    }

    private func stateFileURL(_ supportDir: URL) -> URL {
        supportDir.appendingPathComponent("dependency-update-state.json")
    }

    private func shouldCheck(stateFile: URL) -> Bool {
        let minimumInterval: TimeInterval = 6 * 60 * 60
        guard let data = try? Data(contentsOf: stateFile),
              let state = try? JSONDecoder().decode(State.self, from: data) else {
            return true
        }
        return Date().timeIntervalSince(state.lastCheckedAt) >= minimumInterval
    }

    private func saveState(stateFile: URL) {
        let state = State(lastCheckedAt: Date())
        guard let data = try? JSONEncoder().encode(state) else { return }
        try? data.write(to: stateFile, options: .atomic)
    }

    private func updateYtDlpIfNeeded(supportDir: URL) async throws -> String? {
        let local = existingBinary(named: "yt-dlp")
        let localVersion = local.flatMap { commandOutput(executable: $0, arguments: ["--version"]) }?.trimmingCharacters(in: .whitespacesAndNewlines)
        let latestVersion = try await latestYtDlpVersion()

        if localVersion == latestVersion {
            return nil
        }

        try await downloadAndInstallBinary(
            from: URL(string: "https://github.com/yt-dlp/yt-dlp/releases/latest/download/yt-dlp_macos")!,
            destination: binDirectory(supportDir).appendingPathComponent("yt-dlp")
        )

        let oldLabel = localVersion ?? "not installed"
        return "[INFO] Updated yt-dlp (\(oldLabel) -> \(latestVersion))"
    }

    private func updateFfmpegPairIfNeeded(supportDir: URL) async throws -> [String] {
        let arch = BinaryLocator.currentMacArch()
        let destDir = ffmpegArchBinDirectory(supportDir)
        try fileManager.createDirectory(at: destDir, withIntermediateDirectories: true)

        let ffmpegDest = destDir.appendingPathComponent("ffmpeg")
        let ffprobeDest = destDir.appendingPathComponent("ffprobe")

        let localFfmpegVersion = BinaryLocator.isRunnable(at: ffmpegDest.path)
            ? commandOutput(executable: ffmpegDest.path, arguments: ["-version"]).flatMap(BinaryLocator.parseFfmpegVersion)
            : nil
        let localFfprobeVersion = BinaryLocator.isRunnable(at: ffprobeDest.path)
            ? commandOutput(executable: ffprobeDest.path, arguments: ["-version"]).flatMap(BinaryLocator.parseFfmpegVersion)
            : nil

        let urls = BinaryLocator.ffmpegDownloadURLs(for: arch)
        let (ffmpegZip, ffmpegResponse) = try await session.download(from: urls.ffmpeg)
        defer { try? fileManager.removeItem(at: ffmpegZip) }

        guard let http = ffmpegResponse as? HTTPURLResponse, (200...299).contains(http.statusCode),
              let latestVersion = http.url.flatMap(BinaryLocator.parseFfmpegVersionFromDownloadURL) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not determine latest ffmpeg version"])
        }

        let needsUpdate = localFfmpegVersion != latestVersion
            || localFfprobeVersion != latestVersion
            || !BinaryLocator.isRunnable(at: ffmpegDest.path)
            || !BinaryLocator.isRunnable(at: ffprobeDest.path)

        if !needsUpdate {
            return []
        }

        try installExecutableFromZip(at: ffmpegZip, executableName: "ffmpeg", destination: ffmpegDest)
        try await downloadAndInstallFromZip(
            from: urls.ffprobe,
            executableName: "ffprobe",
            destination: ffprobeDest
        )

        guard BinaryLocator.isRunnable(at: ffmpegDest.path),
              BinaryLocator.isRunnable(at: ffprobeDest.path) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 8, userInfo: [NSLocalizedDescriptionKey: "Installed ffmpeg/ffprobe are not runnable"])
        }

        let oldFfmpeg = localFfmpegVersion ?? "not installed"
        let oldFfprobe = localFfprobeVersion ?? "not installed"
        return [
            "[INFO] Updated ffmpeg (\(oldFfmpeg) -> \(latestVersion))",
            "[INFO] Updated ffprobe (\(oldFfprobe) -> \(latestVersion))"
        ]
    }

    private func ffmpegArchBinDirectory(_ supportDir: URL) -> URL {
        binDirectory(supportDir).appendingPathComponent(BinaryLocator.currentMacArch(), isDirectory: true)
    }

    private func latestYtDlpVersion() async throws -> String {
        let endpoint = URL(string: "https://api.github.com/repos/yt-dlp/yt-dlp/releases/latest")!
        var request = URLRequest(url: endpoint)
        request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 1, userInfo: [NSLocalizedDescriptionKey: "GitHub API request failed"])
        }
        let payload = try JSONDecoder().decode(YtDlpRelease.self, from: data)
        return payload.tag_name
    }

    private func downloadAndInstallBinary(from url: URL, destination: URL) async throws {
        let (tempFile, response) = try await session.download(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 4, userInfo: [NSLocalizedDescriptionKey: "Download failed: \(url.absoluteString)"])
        }
        try installExecutable(at: tempFile, destination: destination)
    }

    private func downloadAndInstallFromZip(from url: URL, executableName: String, destination: URL) async throws {
        let (zipFile, response) = try await session.download(from: url)
        defer { try? fileManager.removeItem(at: zipFile) }
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 5, userInfo: [NSLocalizedDescriptionKey: "Download failed: \(url.absoluteString)"])
        }

        try installExecutableFromZip(at: zipFile, executableName: executableName, destination: destination)
    }

    private func installExecutableFromZip(at zipFile: URL, executableName: String, destination: URL) throws {
        let workDir = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: workDir, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDir) }

        try runCommand(executable: "/usr/bin/ditto", arguments: ["-x", "-k", zipFile.path, workDir.path])

        guard let extracted = findFile(named: executableName, under: workDir) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 6, userInfo: [NSLocalizedDescriptionKey: "\(executableName) not found in archive"])
        }

        try installExecutable(at: extracted, destination: destination)
    }

    private func installExecutable(at source: URL, destination: URL) throws {
        try fileManager.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tempTarget = destination.deletingLastPathComponent().appendingPathComponent("\(destination.lastPathComponent).new")
        if fileManager.fileExists(atPath: tempTarget.path) {
            try fileManager.removeItem(at: tempTarget)
        }
        try fileManager.copyItem(at: source, to: tempTarget)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: tempTarget.path)
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.moveItem(at: tempTarget, to: destination)
    }

    private func findFile(named fileName: String, under root: URL) -> URL? {
        guard let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) else {
            return nil
        }
        for case let url as URL in enumerator {
            if url.lastPathComponent == fileName {
                return url
            }
        }
        return nil
    }

    private func existingBinary(named name: String) -> String? {
        BinaryLocator.resolve(name)
    }

    private func commandOutput(executable: String, arguments: [String]) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe

        do {
            try process.run()
            process.waitUntilExit()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            guard let text = String(data: data, encoding: .utf8), !text.isEmpty else { return nil }
            return text
        } catch {
            return nil
        }
    }

    private func runCommand(executable: String, arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        try process.run()
        process.waitUntilExit()
        if process.terminationStatus != 0 {
            throw NSError(domain: "BinaryAutoUpdater", code: 7, userInfo: [NSLocalizedDescriptionKey: "Command failed: \(executable)"])
        }
    }
}

private struct YtDlpRelease: Decodable {
    let tag_name: String
}

private final class OutputCapture {
    private let lock = NSLock()
    private var text = ""

    func append(_ chunk: String) {
        lock.lock()
        text += chunk
        lock.unlock()
    }

    func snapshot() -> String {
        lock.lock()
        defer { lock.unlock() }
        return text
    }
}

private extension Array where Element: Hashable {
    func uniqued() -> [Element] {
        var seen = Set<Element>()
        return filter { seen.insert($0).inserted }
    }
}
