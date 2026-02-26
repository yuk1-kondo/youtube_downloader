#!/usr/bin/env python3
import platform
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
        self.root.geometry("920x680")
        self.root.minsize(820, 620)

        self.output_dir_var = tk.StringVar(value="downloads")
        self.quality_var = tk.StringVar(value="1080")
        self.audio_only_var = tk.BooleanVar(value=False)
        self.cookies_var = tk.StringVar(value="")
        self.status_var = tk.StringVar(value="Ready")

        self._running = False

        self._configure_style()
        self._build_ui()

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
            text="Mac-style utility: URL batch, quality control, and audio extraction",
            style="SubHeader.TLabel",
        ).pack(anchor=tk.W, pady=(2, 0))

        source_card = ttk.LabelFrame(shell, text=" Source ", padding=12)
        source_card.pack(fill=tk.X, pady=(0, 10))
        ttk.Label(
            source_card, text="YouTube URL(s) - one per line", style="CardTitle.TLabel"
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

        output_card = ttk.LabelFrame(shell, text=" Output ", padding=12)
        output_card.pack(fill=tk.X, pady=(0, 10))

        out_row = ttk.Frame(output_card)
        out_row.pack(fill=tk.X, pady=(0, 8))
        ttk.Label(out_row, text="Save Folder", width=14).pack(side=tk.LEFT)
        self.output_entry = ttk.Entry(out_row, textvariable=self.output_dir_var)
        self.output_entry.pack(side=tk.LEFT, fill=tk.X, expand=True, padx=(0, 8))
        self.output_button = ttk.Button(
            out_row,
            text="Browse...",
            style="Secondary.TButton",
            command=self._choose_output_dir,
        )
        self.output_button.pack(side=tk.LEFT)

        opt_row = ttk.Frame(output_card)
        opt_row.pack(fill=tk.X)
        ttk.Label(opt_row, text="Max Quality", width=14).pack(side=tk.LEFT)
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
            text="Audio only (MP3)",
            variable=self.audio_only_var,
        )
        self.audio_only_check.pack(side=tk.LEFT)

        advanced_card = ttk.LabelFrame(shell, text=" Advanced ", padding=12)
        advanced_card.pack(fill=tk.X, pady=(0, 10))
        cookie_row = ttk.Frame(advanced_card)
        cookie_row.pack(fill=tk.X)
        ttk.Label(cookie_row, text="cookies.txt", width=14).pack(side=tk.LEFT)
        self.cookie_entry = ttk.Entry(cookie_row, textvariable=self.cookies_var)
        self.cookie_entry.pack(side=tk.LEFT, fill=tk.X, expand=True, padx=(0, 8))
        self.cookie_button = ttk.Button(
            cookie_row,
            text="Browse...",
            style="Secondary.TButton",
            command=self._choose_cookies_file,
        )
        self.cookie_button.pack(side=tk.LEFT)

        action_row = ttk.Frame(shell)
        action_row.pack(fill=tk.X, pady=(2, 10))
        self.download_button = ttk.Button(
            action_row,
            text="Start Download",
            style="Primary.TButton",
            command=self._start_download,
        )
        self.download_button.pack(side=tk.LEFT)
        self.clear_button = ttk.Button(
            action_row,
            text="Clear Log",
            style="Secondary.TButton",
            command=self._clear_log,
        )
        self.clear_button.pack(side=tk.LEFT, padx=(8, 0))

        progress_row = ttk.Frame(shell)
        progress_row.pack(fill=tk.X, pady=(0, 10))
        self.progress = ttk.Progressbar(progress_row, mode="indeterminate")
        self.progress.pack(side=tk.LEFT, fill=tk.X, expand=True)
        ttk.Label(
            progress_row, textvariable=self.status_var, style="Status.TLabel"
        ).pack(side=tk.LEFT, padx=(10, 0))

        log_card = ttk.LabelFrame(shell, text=" Activity Log ", padding=12)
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
        self._log("Ready")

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

    def _log(self, message: str):
        def _append():
            self.log_text.insert(tk.END, f"{message}\n")
            self.log_text.see(tk.END)
            if message.startswith("[ERROR]"):
                self.status_var.set("Error")
            elif message.startswith("=== Completed"):
                self.status_var.set("Completed")

        self.root.after(0, _append)

    def _clear_log(self):
        self.log_text.delete("1.0", tk.END)
        self.status_var.set("Ready")

    def _collect_urls(self) -> list[str]:
        lines = self.url_text.get("1.0", tk.END).splitlines()
        return [line.strip() for line in lines if line.strip()]

    def _set_controls_enabled(self, enabled: bool):
        state = tk.NORMAL if enabled else tk.DISABLED
        cb_state = "readonly" if enabled else tk.DISABLED
        self.download_button.configure(state=state)
        self.clear_button.configure(state=state)
        self.output_button.configure(state=state)
        self.cookie_button.configure(state=state)
        self.output_entry.configure(state=state)
        self.cookie_entry.configure(state=state)
        self.audio_only_check.configure(state=state)
        self.quality_combo.configure(state=cb_state)
        self.url_text.configure(state=state)

    def _start_download(self):
        if self._running:
            return

        urls = self._collect_urls()
        if not urls:
            messagebox.showerror("Input Error", "Please enter at least one URL")
            return

        output_dir = self.output_dir_var.get().strip() or "downloads"
        Path(output_dir).mkdir(parents=True, exist_ok=True)
        outtmpl = str(Path(output_dir) / "%(title)s.%(ext)s")

        cookies = self.cookies_var.get().strip() or None
        quality = int(self.quality_var.get())
        audio_only = self.audio_only_var.get()

        self._running = True
        self._set_controls_enabled(False)
        self.progress.start(12)
        self.status_var.set("Downloading...")
        self._log("=== Start ===")
        if not has_ffmpeg():
            self._log(
                "[WARN] ffmpeg not found: merged MP4 and MP3 conversion are limited"
            )
        if not has_js_runtime():
            self._log(
                "[WARN] JavaScript runtime not found (node/deno): some YouTube formats may be unavailable"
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
                download_urls(urls, options)
                self._log("=== Completed ===")
            except Exception as e:
                self._log(f"[ERROR] {e}")
                self.root.after(
                    0, lambda: messagebox.showerror("Download failed", str(e))
                )
            finally:

                def finish():
                    self.progress.stop()
                    self._set_controls_enabled(True)
                    self._running = False

                self.root.after(0, finish)

        threading.Thread(target=worker, daemon=True).start()


def main():
    root = tk.Tk()
    DownloaderApp(root)
    root.mainloop()


if __name__ == "__main__":
    main()
