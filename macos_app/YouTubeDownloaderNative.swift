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
            CommandGroup(replacing: .appInfo) {
                Button("About YouTube Download Studio") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.orderFrontStandardAboutPanel(options: [
                        .applicationVersion: "1.2",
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

    var body: some View {
        ZStack {
            Color(nsColor: .windowBackgroundColor)
                .ignoresSafeArea()

            #if SNAPSHOT_APP
            VStack(spacing: 14) {
                header
                dependencyStrip
                sourceSection
                settingsSection
                actionSection
                logSection
                footer
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 24)
            #else
            ScrollView {
                VStack(spacing: 14) {
                    header
                    dependencyStrip
                    sourceSection
                    settingsSection
                    actionSection
                    logSection
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 24)
            }
            #endif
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
                Text("Batch download videos and audio with native macOS controls")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()

            VStack(alignment: .trailing, spacing: 5) {
                StatusPill(label: vm.statusLabel, tint: vm.statusTint)
                Text(vm.isRunning ? "yt-dlp is active" : "Ready to start")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var dependencyStrip: some View {
        NativeCard {
            HStack(spacing: 8) {
                DependencyChip(name: "yt-dlp", ok: vm.hasYtDlp)
                DependencyChip(name: "ffmpeg", ok: vm.hasFfmpeg)
                DependencyChip(name: "node / deno", ok: vm.hasJsRuntime)
                Spacer(minLength: 8)
                Button("Refresh") { vm.refreshEnvironment() }
                    .buttonStyle(.bordered)
                    .controlSize(.regular)
            }
        }
    }

    private var sourceSection: some View {
        NativeSection(title: "Source URLs", subtitle: "One URL per line") {
            TextEditor(text: $vm.urlsText)
                .font(.system(size: 13, weight: .regular, design: .monospaced))
                .scrollContentBackground(.hidden)
                .padding(8)
                .frame(minHeight: 120, maxHeight: 170)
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
        NativeSection(title: "Download Settings") {
            VStack(alignment: .leading, spacing: 10) {
                inputRow(title: "Save Folder", placeholder: "Output folder", text: $vm.outputFolder) {
                    vm.pickOutputFolder()
                }

                inputRow(title: "cookies.txt", placeholder: "Optional cookie file", text: $vm.cookiesFile) {
                    vm.pickCookiesFile()
                }

                VStack(alignment: .leading, spacing: 8) {
                    Text("Maximum Quality")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)

                    ViewThatFits(in: .horizontal) {
                        Picker("", selection: $vm.quality) {
                            ForEach(DownloadViewModel.qualityOptions, id: \.self) { q in
                                Text("\(q)p").tag(q)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()

                        Picker("Quality", selection: $vm.quality) {
                            ForEach(DownloadViewModel.qualityOptions, id: \.self) { q in
                                Text("\(q)p").tag(q)
                            }
                        }
                        .pickerStyle(.menu)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Toggle("Extract audio only (MP3)", isOn: $vm.audioOnly)
                        .toggleStyle(.switch)

                    Text("Tip: keep cookies empty for public videos")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func inputRow(title: String, placeholder: String, text: Binding<String>, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                TextField(placeholder, text: text)
                    .textFieldStyle(.roundedBorder)
                Button("Browse", action: action)
                    .buttonStyle(.bordered)
            }
        }
    }

    private var actionSection: some View {
        NativeCard {
            HStack(spacing: 10) {
                Button(vm.isRunning ? "Downloading..." : "Download") { vm.startDownload() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(vm.isRunning)

                Button("Clear Log") { vm.clearLog() }
                    .buttonStyle(.bordered)
                    .controlSize(.large)

                Spacer()

                if vm.isRunning {
                    ProgressView()
                        .progressViewStyle(.circular)
                    Text("Running")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var logSection: some View {
        NativeSection(title: "Activity Log") {
            ScrollView {
                Text(vm.logs)
                    .font(.system(size: 12, weight: .regular, design: .monospaced))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .frame(minHeight: 220)
            .padding(10)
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

    private var footer: some View {
        HStack {
            Spacer()
            Text("v\(appVersion) · Developed by YUKI_KONDO")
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
        return "1.0"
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
            .foregroundStyle(tint.opacity(0.95))
            .background(Color(nsColor: .controlBackgroundColor))
            .clipShape(Capsule())
            .overlay(Capsule().stroke(Color(nsColor: .separatorColor), lineWidth: 1))
    }
}

struct DependencyChip: View {
    let name: String
    let ok: Bool

    var body: some View {
        let statusText = ok ? "Installed" : "Missing"
        HStack(spacing: 5) {
            Circle()
                .fill(ok ? .green : .orange)
                .frame(width: 8, height: 8)
            Text("\(name) \(statusText)")
                .font(.caption.weight(.medium))
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(Color(nsColor: .controlBackgroundColor))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(Color(nsColor: .separatorColor), lineWidth: 1))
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
    @Published var logs = "Ready\n"
    @Published var isRunning = false
    @Published var statusLabel = "Ready"
    @Published var statusTint = Color(red: 0.35, green: 0.46, blue: 0.64)

    @Published var hasYtDlp = false
    @Published var hasFfmpeg = false
    @Published var hasJsRuntime = false

    private var currentProcess: Process?

    init() {
        refreshEnvironment()
        runStartupDependencyUpdate()
    }

    private func runStartupDependencyUpdate() {
        Task.detached { [weak self] in
            guard let self else { return }
            let result = await BinaryAutoUpdater.shared.updateIfNeeded()
            await MainActor.run {
                for line in result.logs {
                    self.append(line)
                }
                self.refreshEnvironment()
            }
        }
    }

    func refreshEnvironment() {
        hasYtDlp = Self.resolveBinary("yt-dlp") != nil
        let ffmpeg = Self.resolveBinary("ffmpeg")
        let ffprobe = Self.resolveBinary("ffprobe")
        hasFfmpeg = ffmpeg != nil && ffprobe != nil
        hasJsRuntime = Self.resolveBinary("node") != nil || Self.resolveBinary("deno") != nil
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
        logs = ""
        append("Ready")
        if !isRunning {
            statusLabel = "Ready"
            statusTint = Color(red: 0.35, green: 0.46, blue: 0.64)
        }
    }

    func startDownload() {
        if isRunning { return }

        let urls = urlsText
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !urls.isEmpty else {
            append("[ERROR] Please add at least one URL")
            statusLabel = "Input Error"
            statusTint = .orange
            return
        }

        guard let ytDlpBin = Self.resolveBinary("yt-dlp") else {
            append("[ERROR] yt-dlp not found. Internet connection may be required on first launch to download dependencies")
            append("[INFO] If this persists, install manually: brew install yt-dlp ffmpeg")
            statusLabel = "Dependency Missing"
            statusTint = .orange
            return
        }

        do {
            try FileManager.default.createDirectory(atPath: expandPath(outputFolder), withIntermediateDirectories: true)
        } catch {
            append("[ERROR] Could not create output folder: \(error.localizedDescription)")
            statusLabel = "Folder Error"
            statusTint = .red
            return
        }

        let ffmpegBin = Self.resolveBinary("ffmpeg")
        let ffprobeBin = Self.resolveBinary("ffprobe")
        let hasFfmpegPair = ffmpegBin != nil && ffprobeBin != nil

        if !hasFfmpegPair {
            append("[WARN] ffmpeg/ffprobe not found, merge and MP3 conversion may be limited")
        }
        if !hasJsRuntime {
            append("[WARN] node/deno not found, some formats may be missing")
        }

        isRunning = true
        statusLabel = "Downloading"
        statusTint = Color(red: 0.32, green: 0.45, blue: 0.71)
        append("=== Start ===")

        var commonArgs: [String] = [
            "--newline",
            "--no-playlist",
            "--no-update",
            "-o", "\(expandPath(outputFolder))/%(title)s.%(ext)s"
        ]

        if let cookies = optionalPath(cookiesFile) {
            commonArgs += ["--cookies", cookies]
        }

        if hasFfmpegPair, let ffmpegBin {
            commonArgs += ["--ffmpeg-location", URL(fileURLWithPath: ffmpegBin).deletingLastPathComponent().path]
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
                if proc.terminationStatus == 0 {
                    self.append("=== Completed ===")
                    if !audioOnly,
                       requestedQuality > 360,
                       outputText.contains("Downloading 1 format(s): 18") {
                        self.append("[WARN] Only 360p format was available from YouTube for this video. Try updating yt-dlp or using cookies.txt for better quality.")
                    }
                    self.statusLabel = "Completed"
                    self.statusTint = .green
                } else {
                    let shouldRetry403 = hasFallback && outputText.contains("HTTP Error 403")
                    if shouldRetry403, let fallbackArguments {
                        self.append("[WARN] YouTube returned 403 in default mode. Retrying with compatibility client (quality may be limited)")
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
                    self.append("[ERROR] Process exited with code \(proc.terminationStatus)")
                    self.statusLabel = "Failed"
                    self.statusTint = .red
                }
                self.isRunning = false
                self.currentProcess = nil
            }
        }

        do {
            try process.run()
            currentProcess = process
        } catch {
            isRunning = false
            append("[ERROR] Could not start yt-dlp: \(error.localizedDescription)")
            statusLabel = "Launch Error"
            statusTint = .red
        }
    }

    private func append(_ message: String) {
        if message.isEmpty { return }
        logs += message
        if !message.hasSuffix("\n") {
            logs += "\n"
        }
    }

    private func optionalPath(_ path: String) -> String? {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return nil }
        return expandPath(trimmed)
    }

    private func expandPath(_ path: String) -> String {
        NSString(string: path).expandingTildeInPath
    }

    private static func resolveBinary(_ name: String) -> String? {
        if let managed = managedBinary(name) {
            return managed
        }

        if let bundled = bundledBinary(name) {
            return bundled
        }

        let envPath = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let envDirs = envPath.split(separator: ":").map(String.init)
        let defaultDirs = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]
        let dirs = (envDirs + defaultDirs).uniqued()

        for dir in dirs {
            let candidate = URL(fileURLWithPath: dir).appendingPathComponent(name).path
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    private static func bundledBinary(_ name: String) -> String? {
        guard let resourceURL = Bundle.main.resourceURL else { return nil }
        let candidate = resourceURL.appendingPathComponent("bin").appendingPathComponent(name).path
        if FileManager.default.isExecutableFile(atPath: candidate) {
            return candidate
        }
        return nil
    }

    private static func managedBinary(_ name: String) -> String? {
        guard let supportDir = applicationSupportDirectory() else { return nil }
        let candidate = supportDir
            .appendingPathComponent("bin", isDirectory: true)
            .appendingPathComponent(name)
            .path
        if FileManager.default.isExecutableFile(atPath: candidate) {
            return candidate
        }
        return nil
    }

    private static func applicationSupportDirectory() -> URL? {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first?
            .appendingPathComponent("YouTubeDownloadStudio", isDirectory: true)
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
        let latestVersion = try await latestFfmpegVersionFromHead()

        let localFfmpegVersion = existingBinary(named: "ffmpeg")
            .flatMap { commandOutput(executable: $0, arguments: ["-version"]) }
            .flatMap(parseFfmpegVersion)
        let localFfprobeVersion = existingBinary(named: "ffprobe")
            .flatMap { commandOutput(executable: $0, arguments: ["-version"]) }
            .flatMap(parseFfmpegVersion)

        if localFfmpegVersion == latestVersion && localFfprobeVersion == latestVersion {
            return []
        }

        let ffmpegURL = URL(string: "https://evermeet.cx/ffmpeg/getrelease/zip")!
        let ffprobeURL = URL(string: "https://evermeet.cx/ffmpeg/getrelease/ffprobe/zip")!

        try await downloadAndInstallFromZip(
            from: ffmpegURL,
            executableName: "ffmpeg",
            destination: binDirectory(supportDir).appendingPathComponent("ffmpeg")
        )
        try await downloadAndInstallFromZip(
            from: ffprobeURL,
            executableName: "ffprobe",
            destination: binDirectory(supportDir).appendingPathComponent("ffprobe")
        )

        let oldFfmpeg = localFfmpegVersion ?? "not installed"
        let oldFfprobe = localFfprobeVersion ?? "not installed"
        return [
            "[INFO] Updated ffmpeg (\(oldFfmpeg) -> \(latestVersion))",
            "[INFO] Updated ffprobe (\(oldFfprobe) -> \(latestVersion))"
        ]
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

    private func latestFfmpegVersionFromHead() async throws -> String {
        var request = URLRequest(url: URL(string: "https://evermeet.cx/ffmpeg/getrelease/zip")!)
        request.httpMethod = "HEAD"
        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse,
              let disposition = http.value(forHTTPHeaderField: "Content-Disposition") else {
            throw NSError(domain: "BinaryAutoUpdater", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not read ffmpeg release headers"])
        }

        guard let filename = captureFirstGroup(pattern: "filename=\"?([^\";]+)", in: disposition),
              let version = captureFirstGroup(pattern: "(\\d+\\.\\d+(?:\\.\\d+)?)", in: filename) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not parse ffmpeg version"])
        }
        return version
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
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(domain: "BinaryAutoUpdater", code: 5, userInfo: [NSLocalizedDescriptionKey: "Download failed: \(url.absoluteString)"])
        }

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
        if let supportDir = supportDirectory() {
            let managed = binDirectory(supportDir).appendingPathComponent(name).path
            if fileManager.isExecutableFile(atPath: managed) {
                return managed
            }
        }

        if let resourceURL = Bundle.main.resourceURL {
            let bundled = resourceURL.appendingPathComponent("bin").appendingPathComponent(name).path
            if fileManager.isExecutableFile(atPath: bundled) {
                return bundled
            }
        }

        let envPath = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let envDirs = envPath.split(separator: ":").map(String.init)
        let defaultDirs = ["/opt/homebrew/bin", "/usr/local/bin", "/usr/bin", "/bin", "/usr/sbin", "/sbin"]

        for dir in (envDirs + defaultDirs).uniqued() {
            let candidate = URL(fileURLWithPath: dir).appendingPathComponent(name).path
            if fileManager.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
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

    private func parseFfmpegVersion(_ output: String) -> String? {
        captureFirstGroup(pattern: "ff(?:mpeg|probe) version\\s+([^\\s]+)", in: output)
    }

    private func captureFirstGroup(pattern: String, in text: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range),
              match.numberOfRanges > 1,
              let valueRange = Range(match.range(at: 1), in: text) else {
            return nil
        }
        return String(text[valueRange])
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
