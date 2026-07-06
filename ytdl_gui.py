#!/usr/bin/env python3
import platform
import subprocess
import threading
import tkinter as tk
from pathlib import Path
from tkinter import filedialog, messagebox, ttk

from downloader_core import build_options, download_urls, has_ffmpeg, has_js_runtime


class TkLogger:
    def __init__(self, callback):
        self.callback = callback

    def debug(self, msg):
        self.callback(msg)

    def warning(self, msg):
        self.callback(f"[WARN] {msg}")

    def error(self, msg):
        self.callback(f"[ERROR] {msg}")


class DownloaderApp:
    def __init__(self, root: tk.Tk):
        self.root = root
        self.root.title("YouTube Downloader")
        self.root.geometry("920x720")
        self.root.minsize(820, 640)

        self.output_dir_var = tk.StringVar(value=str(Path.home() / "Downloads"))
        self.quality_var = tk.StringVar(value="1080")
        self.audio_only_var = tk.BooleanVar(value=False)
        self.cookies_var = tk.StringVar(value="")
        self.status_var = tk.StringVar(value="準備完了")
        self.progress_detail_var = tk.StringVar(value="")

        self._running = False
        self._cancel_requested = False
        self._worker_thread = None

        self._configure_style()
        self._build_ui()
        self._refresh_dependency_status()
        self.audio_only_var.trace_add("write", lambda *_: self._sync_quality_state())

    def _configure_style(self):
        style = ttk.Style(self.root)
        if platform.system() == "Darwin" and "aqua" in style.theme_names():
            style.theme_use("aqua")
        elif "clam" in style.theme_names():
            style.theme_use("clam")

        style.configure("Header.TLabel", font=("SF Pro Display", 24, "bold"))
        style.configure("SubHeader.TLabel", font=("SF Pro Text", 12))
        style.configure("CardTitle.TLabel", font=("SF Pro Text", 12, "bold"))
        style.configure("Primary.TButton", padding=(14, 8))
        style.configure("Secondary.TButton", padding=(10, 8))
        style.configure("Status.TLabel", font=("SF Pro Text", 11))
        style.configure("Warn.TLabel", font=("SF Pro Text", 11), foreground="#B45309")

    def _build_ui(self):
        shell = ttk.Frame(self.root, padding=16)
        shell.pack(fill=tk.BOTH, expand=True)

        header = ttk.Frame(shell)
        header.pack(fill=tk.X, pady=(0, 12))
        ttk.Label(header, text="YouTube Downloader", style="Header.TLabel").pack(
            anchor=tk.W
        )
        ttk.Label(
            header,
            text="YouTube 動画・音声をバッチダウンロード",
            style="SubHeader.TLabel",
        ).pack(anchor=tk.W, pady=(2, 0))

        deps_card = ttk.LabelFrame(shell, text=" 依存関係 ", padding=12)
        deps_card.pack(fill=tk.X, pady=(0, 10))
        self.deps_label = ttk.Label(deps_card, text="", style="Status.TLabel", wraplength=820)
        self.deps_label.pack(anchor=tk.W)
        self.deps_warn_label = ttk.Label(deps_card, text="", style="Warn.TLabel", wraplength=820)
        self.deps_warn_label.pack(anchor=tk.W, pady=(6, 0))

        source_card = ttk.LabelFrame(shell, text=" ソース URL ", padding=12)
        source_card.pack(fill=tk.X, pady=(0, 10))
        ttk.Label(
            source_card, text="1行に1つの URL を入力", style="CardTitle.TLabel"
        ).pack(anchor=tk.W)
        self.url_text = tk.Text(
            source_card,
            height=7,
            relief=tk.FLAT,
            borderwidth=0,
            padx=10,
            pady=10,
            font=("SF Pro Text", 12),
        )
        self.url_text.pack(fill=tk.X, pady=(8, 2))

        output_card = ttk.LabelFrame(shell, text=" ダウンロード設定 ", padding=12)
        output_card.pack(fill=tk.X, pady=(0, 10))

        out_row = ttk.Frame(output_card)
        out_row.pack(fill=tk.X, pady=(0, 8))
        ttk.Label(out_row, text="保存先フォルダ", width=16).pack(side=tk.LEFT)
        self.output_entry = ttk.Entry(out_row, textvariable=self.output_dir_var)
        self.output_entry.pack(side=tk.LEFT, fill=tk.X, expand=True, padx=(0, 8))
        self.output_button = ttk.Button(
            out_row,
            text="参照...",
            style="Secondary.TButton",
            command=self._choose_output_dir,
        )
        self.output_button.pack(side=tk.LEFT)

        cookie_row = ttk.Frame(output_card)
        cookie_row.pack(fill=tk.X, pady=(0, 8))
        ttk.Label(cookie_row, text="Cookie ファイル", width=16).pack(side=tk.LEFT)
        self.cookie_entry = ttk.Entry(cookie_row, textvariable=self.cookies_var)
        self.cookie_entry.pack(side=tk.LEFT, fill=tk.X, expand=True, padx=(0, 8))
        self.cookie_button = ttk.Button(
            cookie_row,
            text="参照...",
            style="Secondary.TButton",
            command=self._choose_cookies_file,
        )
        self.cookie_button.pack(side=tk.LEFT)

        opt_row = ttk.Frame(output_card)
        opt_row.pack(fill=tk.X)
        self.quality_label = ttk.Label(opt_row, text="最高画質", width=16)
        self.quality_label.pack(side=tk.LEFT)
        self.quality_combo = ttk.Combobox(
            opt_row,
            textvariable=self.quality_var,
            values=["2160", "1440", "1080", "720", "480", "360"],
            width=8,
            state="readonly",
        )
        self.quality_combo.pack(side=tk.LEFT, padx=(0, 18))
        self.audio_only_check = ttk.Checkbutton(
            opt_row,
            text="音声のみ抽出（MP3）",
            variable=self.audio_only_var,
        )
        self.audio_only_check.pack(side=tk.LEFT)

        self.audio_hint_label = ttk.Label(
            output_card,
            text="",
            style="SubHeader.TLabel",
        )
        self.audio_hint_label.pack(anchor=tk.W, pady=(8, 0))

        action_row = ttk.Frame(shell)
        action_row.pack(fill=tk.X, pady=(2, 10))
        self.download_button = ttk.Button(
            action_row,
            text="ダウンロード",
            style="Primary.TButton",
            command=self._start_download,
        )
        self.download_button.pack(side=tk.LEFT)
        self.cancel_button = ttk.Button(
            action_row,
            text="キャンセル",
            style="Secondary.TButton",
            command=self._cancel_download,
            state=tk.DISABLED,
        )
        self.cancel_button.pack(side=tk.LEFT, padx=(8, 0))
        self.clear_button = ttk.Button(
            action_row,
            text="ログをクリア",
            style="Secondary.TButton",
            command=self._clear_log,
        )
        self.clear_button.pack(side=tk.LEFT, padx=(8, 0))
        self.finder_button = ttk.Button(
            action_row,
            text="Finder で表示",
            style="Secondary.TButton",
            command=self._show_in_finder,
            state=tk.DISABLED,
        )
        self.finder_button.pack(side=tk.LEFT, padx=(8, 0))

        progress_row = ttk.Frame(shell)
        progress_row.pack(fill=tk.X, pady=(0, 10))
        self.progress = ttk.Progressbar(progress_row, mode="indeterminate")
        self.progress.pack(side=tk.LEFT, fill=tk.X, expand=True)
        status_col = ttk.Frame(progress_row)
        status_col.pack(side=tk.LEFT, padx=(10, 0))
        ttk.Label(status_col, textvariable=self.status_var, style="Status.TLabel").pack(anchor=tk.W)
        ttk.Label(
            status_col,
            textvariable=self.progress_detail_var,
            style="SubHeader.TLabel",
        ).pack(anchor=tk.W)

        log_card = ttk.LabelFrame(shell, text=" 実行ログ ", padding=12)
        log_card.pack(fill=tk.BOTH, expand=True)
        self.log_text = tk.Text(
            log_card,
            relief=tk.FLAT,
            borderwidth=0,
            padx=10,
            pady=10,
            font=("Menlo", 11),
        )
        self.log_text.pack(fill=tk.BOTH, expand=True)
        self._log("準備完了")
        self._sync_quality_state()

    def _refresh_dependency_status(self):
        yt = "利用可能" if self._has_ytdlp() else "未検出"
        ff = "利用可能" if has_ffmpeg() else "未検出"
        js = "利用可能" if has_js_runtime() else "未検出"
        self.deps_label.configure(
            text=f"yt-dlp: {yt}   ffmpeg: {ff}   node/deno: {js}"
        )

        warnings = []
        if not self._has_ytdlp():
            warnings.append("yt-dlp が見つかりません。")
        if not has_ffmpeg():
            warnings.append("ffmpeg がないため MP3 変換と MP4 結合が制限されます。")
        if not has_js_runtime():
            warnings.append("node/deno がないため一部形式が取得できない場合があります。")
        self.deps_warn_label.configure(text=" ".join(warnings))

    def _has_ytdlp(self) -> bool:
        from shutil import which

        return which("yt-dlp") is not None

    def _sync_quality_state(self):
        audio_only = self.audio_only_var.get()
        state = tk.DISABLED if audio_only else "readonly"
        self.quality_combo.configure(state=state if not self._running else tk.DISABLED)
        self.quality_label.configure(foreground="#999999" if audio_only else "")
        self.audio_hint_label.configure(
            text="音声のみモードでは画質設定は使用されません" if audio_only else ""
        )

    def _choose_output_dir(self):
        selected = filedialog.askdirectory()
        if selected:
            self.output_dir_var.set(selected)

    def _choose_cookies_file(self):
        selected = filedialog.askopenfilename(
            filetypes=[("Text Files", "*.txt"), ("All Files", "*.*")]
        )
        if selected:
            self.cookies_var.set(selected)

    def _show_in_finder(self):
        output_dir = self.output_dir_var.get().strip() or str(Path.home() / "Downloads")
        path = str(Path(output_dir).expanduser())
        if platform.system() == "Darwin":
            subprocess.run(["open", path], check=False)

    def _log(self, message: str):
        def _append():
            self.log_text.insert(tk.END, f"{message}\n")
            self.log_text.see(tk.END)
            if message.startswith("[ERROR]"):
                self.status_var.set("失敗")
            elif message.startswith("=== 完了"):
                self.status_var.set("完了")
                self.finder_button.configure(state=tk.NORMAL)
            elif message.startswith("=== キャンセル"):
                self.status_var.set("キャンセル")
            elif message.startswith("[download]") and "%" in message:
                self.progress_detail_var.set(message.strip())

        self.root.after(0, _append)

    def _clear_log(self):
        if self._running:
            return
        self.log_text.delete("1.0", tk.END)
        self.status_var.set("準備完了")
        self.progress_detail_var.set("")
        self.finder_button.configure(state=tk.DISABLED)

    def _collect_urls(self) -> list[str]:
        lines = self.url_text.get("1.0", tk.END).splitlines()
        return [line.strip() for line in lines if line.strip()]

    def _set_controls_enabled(self, enabled: bool):
        state = tk.NORMAL if enabled else tk.DISABLED
        cb_state = "readonly" if enabled and not self.audio_only_var.get() else tk.DISABLED
        self.download_button.configure(state=state)
        self.cancel_button.configure(state=tk.DISABLED if enabled else tk.NORMAL)
        self.clear_button.configure(state=state)
        self.output_button.configure(state=state)
        self.cookie_button.configure(state=state)
        self.output_entry.configure(state=state)
        self.cookie_entry.configure(state=state)
        self.audio_only_check.configure(state=state)
        self.quality_combo.configure(state=cb_state if enabled else tk.DISABLED)
        self.url_text.configure(state=state)

    def _cancel_download(self):
        self._cancel_requested = True
        self.status_var.set("キャンセル中...")
        self._log("[INFO] キャンセルを要求しました")

    def _start_download(self):
        if self._running:
            return

        urls = self._collect_urls()
        if not urls:
            messagebox.showerror("入力エラー", "YouTube の URL を1件以上入力してください。")
            return

        if not self._has_ytdlp():
            messagebox.showerror(
                "依存関係不足",
                "yt-dlp が見つかりません。brew install yt-dlp ffmpeg を実行してください。",
            )
            return

        output_dir = self.output_dir_var.get().strip() or str(Path.home() / "Downloads")
        Path(output_dir).mkdir(parents=True, exist_ok=True)
        outtmpl = str(Path(output_dir) / "%(title)s.%(ext)s")

        cookies = self.cookies_var.get().strip() or None
        quality = int(self.quality_var.get())
        audio_only = self.audio_only_var.get()

        self._running = True
        self._cancel_requested = False
        self.finder_button.configure(state=tk.DISABLED)
        self._set_controls_enabled(False)
        self.progress.start(12)
        self.status_var.set("ダウンロード中...")
        self.progress_detail_var.set("")
        self._log("=== 開始 ===")
        if not has_ffmpeg():
            self._log("[WARN] ffmpeg が見つかりません: MP3 変換と MP4 結合は制限されます")
        if not has_js_runtime():
            self._log(
                "[WARN] node/deno が見つかりません: 一部の YouTube 形式が利用できない場合があります"
            )

        logger = TkLogger(self._log)

        def worker():
            try:
                options = build_options(
                    outtmpl,
                    audio_only=audio_only,
                    quality=None if audio_only else quality,
                    cookies=cookies,
                    logger=logger,
                )
                if self._cancel_requested:
                    self._log("=== キャンセル ===")
                    return
                download_urls(urls, options)
                if self._cancel_requested:
                    self._log("=== キャンセル ===")
                else:
                    self._log("=== 完了 ===")
            except Exception as e:
                if self._cancel_requested:
                    self._log("=== キャンセル ===")
                else:
                    self._log(f"[ERROR] {e}")
                    self.root.after(
                        0, lambda: messagebox.showerror("ダウンロード失敗", str(e))
                    )
            finally:

                def finish():
                    self.progress.stop()
                    self._set_controls_enabled(True)
                    self._running = False
                    self._sync_quality_state()

                self.root.after(0, finish)

        self._worker_thread = threading.Thread(target=worker, daemon=True)
        self._worker_thread.start()


def main():
    root = tk.Tk()
    DownloaderApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
