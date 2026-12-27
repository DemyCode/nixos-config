#!/usr/bin/env python3
import array
import codecs
import math
import os
import re
import signal
import subprocess
import sys
import threading
import time

import cairo
import gi

gi.require_foreign("cairo")
gi.require_version("Gdk", "4.0")
gi.require_version("Gtk", "4.0")
gi.require_version("GLibUnix", "2.0")
gi.require_version("Gtk4LayerShell", "1.0")
from gi.repository import Gdk, GLib, GLibUnix, Gtk
from gi.repository import Gtk4LayerShell as LayerShell

WHISPER = "@whisperStream@"
RECORD = "@pwRecord@"
SILENCE = 200
MIC = 50
WINDOW = 5.5
ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]")
NOISE = re.compile(r"\[[^\]]*\]|\([^)]*\)|\*[^*]*\*")
GHOSTS = {
    "thank you", "thank you very much", "thanks", "thanks for watching", "thank you for watching",
    "thank you so much for watching", "please subscribe", "you", "bye", "okay", "so",
    "subtitles by the amaraorg community", "ill see you next time", "see you next time",
    "merci", "merci beaucoup", "merci davoir regard", "merci  vous", "au revoir",
    "soustitrage socit radiocanada", "soustitres raliss par la communaut damaraorg",
    "soustitrage stfr", "sous titres par amaraorg",
}

CSS = """
window { background: transparent; }
.caption { background: rgba(24, 25, 38, 0.9); border-radius: 20px; padding: 16px 26px; }
.tag { font-size: 13px; font-weight: 700; padding: 4px 12px; border-radius: 999px; color: #181926; margin-top: 4px; }
.them { background: #8aadf4; }
.you { background: #a6da95; }
.text { color: rgba(202, 211, 245, 0.5); font-size: 23px; }
.active { color: #ffffff; font-weight: 600; }
.history { margin-top: 8px; }
.line { color: rgba(202, 211, 245, 0.85); font-size: 16px; }
.line-them { color: #8aadf4; font-weight: 700; font-size: 16px; }
.line-you { color: #a6da95; font-weight: 700; font-size: 16px; }
.stamp { color: rgba(202, 211, 245, 0.4); font-size: 13px; }
.close { background: none; border: none; box-shadow: none; color: rgba(202, 211, 245, 0.5); font-size: 18px; min-width: 24px; min-height: 24px; padding: 0; margin: -6px -14px -6px 0; }
.close:hover { color: #ed8796; }
"""


def clean(text):
    text = " ".join(NOISE.sub("", text).split())
    sentences = [part for part in re.split(r"(?<=[.!?])\s+", text) if part]
    kept = [part for part in sentences if re.sub(r"[^a-z ]", "", part.lower()).strip() not in GHOSTS]
    return " ".join(kept)


def tail(text, size):
    if len(text) <= size:
        return text
    cut = text[-size:]
    return "…" + cut[cut.find(" ") + 1:]


class Captions(Gtk.Application):
    def __init__(self, model, desktop):
        super().__init__(application_id="local.WhisperCaptions")
        self.model = model
        self.sources = [("Them", "them", desktop, "interview_desktop_audio"), ("You", "you", "-1", None)]
        self.processes = []
        self.heard = {}
        self.pending = {}
        self.started = time.monotonic()
        self.clickable = None
        self.lock = threading.Lock()
        folder = os.path.expanduser("~/Documents/transcripts")
        os.makedirs(folder, exist_ok=True)
        path = os.path.join(folder, time.strftime("%Y-%m-%d_%H-%M-%S.txt"))
        self.transcript = open(path, "a", buffering=1)
        latest = os.path.join(folder, "latest.txt")
        if os.path.lexists(latest):
            os.remove(latest)
        os.symlink(path, latest)

    def do_activate(self):
        provider = Gtk.CssProvider()
        provider.load_from_string(CSS)
        Gtk.StyleContext.add_provider_for_display(
            Gdk.Display.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION
        )
        window = Gtk.ApplicationWindow(application=self)
        LayerShell.init_for_window(window)
        LayerShell.set_namespace(window, "whisper-captions")
        LayerShell.set_layer(window, LayerShell.Layer.OVERLAY)
        LayerShell.set_anchor(window, LayerShell.Edge.BOTTOM, True)
        LayerShell.set_margin(window, LayerShell.Edge.BOTTOM, 56)
        LayerShell.set_keyboard_mode(window, LayerShell.KeyboardMode.NONE)
        box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        box.add_css_class("caption")
        close = Gtk.Button(label="✕", halign=Gtk.Align.END)
        close.add_css_class("close")
        close.connect("clicked", lambda *_: self.stop())
        box.append(close)
        self.lines = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
        self.scroll = Gtk.ScrolledWindow(min_content_height=420, max_content_height=420, propagate_natural_width=True)
        self.scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        self.scroll.set_child(self.lines)
        self.scroll.add_css_class("history")
        self.revealer = Gtk.Revealer(transition_type=Gtk.RevealerTransitionType.SLIDE_UP)
        self.revealer.set_child(self.scroll)
        box.append(self.revealer)
        for name, css, device, target in self.sources:
            row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=14)
            tag = Gtk.Label(label=name, valign=Gtk.Align.START, width_chars=5)
            tag.add_css_class("tag")
            tag.add_css_class(css)
            text = Gtk.Label(label="…", xalign=0, wrap=True, width_chars=70, max_width_chars=70)
            text.add_css_class("text")
            row.append(tag)
            row.append(text)
            box.append(row)
            process = subprocess.Popen(
                [WHISPER, "-m", self.model, "-l", "auto", "--step", "500", "--length", "5000", "-nf", "-c", device],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
            )
            self.processes.append(process)
            threading.Thread(target=self.read, args=(process, name, text), daemon=True).start()
            record = subprocess.Popen(
                [RECORD, "--rate", "16000", "--channels", "1", "--format", "s16"]
                + (["--target", target] if target else [])
                + ["-"],
                stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
            )
            self.processes.append(record)
            threading.Thread(target=self.listen, args=(record, name, target is None), daemon=True).start()
        stop = Gtk.GestureClick(button=3)
        stop.connect("pressed", lambda *_: self.stop())
        box.add_controller(stop)
        toggle = Gtk.GestureClick(button=1)
        toggle.connect("pressed", lambda *_: self.toggle())
        box.add_controller(toggle)
        window.set_child(box)
        window.present()
        self.window = window
        GLib.timeout_add(50, self.fade)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGTERM, self.stop)
        GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, signal.SIGINT, self.stop)

    def listen(self, process, name, adaptive):
        floor = None
        while chunk := process.stdout.read(3200):
            samples = array.array("h", chunk[: len(chunk) // 2 * 2])
            if not samples:
                continue
            level = math.sqrt(sum(s * s for s in samples) / len(samples))
            if not adaptive:
                loud = level > SILENCE
            else:
                floor = level if floor is None or level < floor else floor
                loud = level > max(MIC, floor * 4)
                floor += 0 if loud else (level - floor) * 0.01
            if loud:
                self.heard[name] = time.monotonic()

    def speaking(self, name):
        return time.monotonic() - self.heard.get(name, -WINDOW) < WINDOW

    def fade(self):
        keep = (
            time.monotonic() - self.started < WINDOW
            or self.revealer.get_reveal_child()
            or any(self.speaking(name) for name, _, _, _ in self.sources)
        )
        opacity = self.window.get_opacity()
        opacity = min(1.0, opacity + 0.25) if keep else max(0.0, opacity - 0.05)
        self.window.set_opacity(opacity)
        surface = self.window.get_surface()
        if surface is not None and (opacity > 0) != self.clickable:
            self.clickable = opacity > 0
            size = 100000 if self.clickable else 0
            surface.set_input_region(cairo.Region(cairo.RectangleInt(0, 0, size, size)))
        return True

    def toggle(self):
        self.revealer.set_reveal_child(not self.revealer.get_reveal_child())
        GLib.timeout_add(300, self.bottom)

    def bottom(self):
        adjustment = self.scroll.get_vadjustment()
        adjustment.set_value(adjustment.get_upper())
        return False

    def save(self, name, text):
        if text:
            stamp = time.strftime("%H:%M:%S")
            with self.lock:
                self.transcript.write(f"{stamp} {name}: {text}\n")
            GLib.idle_add(self.add, stamp, name, text)

    def add(self, stamp, name, text):
        row = Gtk.Box(orientation=Gtk.Orientation.HORIZONTAL, spacing=10)
        for value, css, extra in ((stamp, "stamp", {}), (name, f"line-{name.lower()}", {}), (text, "line", {"wrap": True, "hexpand": True})):
            label = Gtk.Label(label=value, xalign=0, valign=Gtk.Align.START, **extra)
            label.add_css_class(css)
            row.append(label)
        adjustment = self.scroll.get_vadjustment()
        follow = adjustment.get_value() >= adjustment.get_upper() - adjustment.get_page_size() - 20
        self.lines.append(row)
        if follow:
            GLib.idle_add(self.bottom)
        return False

    def read(self, process, name, label):
        decoder = codecs.getincrementaldecoder("utf-8")("ignore")
        fd = process.stdout.fileno()
        previous, current = "", ""
        while chunk := os.read(fd, 65536):
            for ch in ANSI.sub("", decoder.decode(chunk)):
                if ch == "\n":
                    if clean(current) and self.speaking(name):
                        previous = clean(current)
                        self.save(name, previous)
                    current = ""
                elif ch == "\r":
                    current = ""
                else:
                    current += ch
            live = clean(current) if self.speaking(name) else ""
            self.pending[name] = live
            shown = tail(" ".join(part for part in (previous, live) if part), 140)
            GLib.idle_add(self.show, label, shown, bool(live))
        GLib.idle_add(self.stop)

    def show(self, label, text, active):
        label.set_text(text or "…")
        if active:
            label.add_css_class("active")
        else:
            label.remove_css_class("active")
        return False

    def stop(self, *_):
        for process in self.processes:
            if process.poll() is None:
                process.terminate()
        for name, text in list(self.pending.items()):
            self.save(name, text)
        self.pending.clear()
        self.quit()
        return False


Captions(sys.argv[1], sys.argv[2]).run([])
