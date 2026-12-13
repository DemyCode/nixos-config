{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:
let
  secrets = builtins.fromTOML (builtins.readFile inputs.secrets);
  rclone = "${pkgs.rclone}/bin/rclone";
in
{
  imports = [
    ../../modules/nixos/hardware/amd.nix
    ../../modules/nixos/workstation.nix
    ../../modules/nixos/locale.nix
    ../../modules/nixos/openssh.nix
  ];

  boot.initrd.availableKernelModules = [
    "nvme"
    "xhci_pci"
    "ahci"
    "usb_storage"
    "usbhid"
    "sd_mod"
  ];
  fileSystems."/" = {
    device = "/dev/disk/by-uuid/88a22c74-e2d3-4e02-ab95-5211a3e407eb";
    fsType = "ext4";
  };
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/3B56-768E";
    fsType = "vfat";
    options = [
      "fmask=0077"
      "dmask=0077"
    ];
  };
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 16 * 1024;
    }
  ];

  nixpkgs.config.problems.handlers."gtk+".broken = "warn";
  hardware.enableRedistributableFirmware = true;

  i18n.extraLocaleSettings = lib.genAttrs [
    "LC_ADDRESS"
    "LC_IDENTIFICATION"
    "LC_MEASUREMENT"
    "LC_MONETARY"
    "LC_NAME"
    "LC_NUMERIC"
    "LC_PAPER"
    "LC_TELEPHONE"
    "LC_TIME"
  ] (_: "fr_FR.UTF-8");

  services.displayManager.sddm.enable = true;
  services.displayManager.sddm.wayland.enable = true;
  services.desktopManager.plasma6.enable = true;
  services.printing.enable = true;

  programs.steam.enable = true;
  programs.obs-studio = {
    enable = true;
    enableVirtualCamera = true;
  };
  programs.gpu-screen-recorder = {
    enable = true;
    ui.enable = true;
  };
  programs.fish.enable = true;
  programs.appimage.enable = true;
  programs.appimage.binfmt = true;
  programs.virt-manager.enable = true;

  hardware.bluetooth.settings.General = {
    Privacy = "device";
    JustWorksRepairing = "always";
    Class = "0x000100";
    FastConnectable = "true";
  };
  hardware.xone.enable = true;
  hardware.nvidia-container-toolkit.enable = true;
  hardware.nvidia.powerManagement.enable = true;
  hardware.nvidia.package = config.boot.kernelPackages.nvidiaPackages.stable;

  services.udev.packages = [
    (pkgs.writeTextDir "lib/udev/rules.d/70-xbox-bluetooth-hidraw.rules" ''
      KERNEL=="hidraw*", KERNELS=="*045E:*", MODE="0660", TAG+="uaccess"
    '')
  ];

  nixpkgs.config.cudaCapabilities = [ "12.0" ];
  services.pipewire.extraConfig.pipewire."90-interview-desktop-audio" = {
    "context.modules" = [
      {
        name = "libpipewire-module-loopback";
        args = {
          "node.description" = "Interview Desktop Audio";
          "capture.props" = {
            "node.name" = "interview_desktop_capture";
            "stream.capture.sink" = true;
            "node.passive" = true;
          };
          "playback.props" = {
            "node.name" = "interview_desktop_audio";
            "node.description" = "Interview Desktop Audio";
            "media.class" = "Audio/Source";
            "priority.session" = 0;
          };
        };
      }
    ];
  };

  services.fwupd.enable = false;
  services.mullvad-vpn.enable = true;
  services.mullvad-vpn.gui.enable = true;
  services.cloudflare-warp.enable = true;
  systemd.services.cloudflare-warp = {
    wantedBy = lib.mkForce [ ];
    conflicts = [ "mullvad-daemon.service" ];
  };
  services.swapspace.enable = true;
  services.sunshine = {
    enable = true;
    autoStart = true;
    capSysAdmin = true;
    openFirewall = true;
  };
  networking.firewall.allowedTCPPorts = [ 57621 ];

  users.groups.libvirtd.members = [ "your_username" ];
  virtualisation.libvirtd.enable = true;
  virtualisation.spiceUSBRedirection.enable = true;
  users.users.nixos.extraGroups = [
    "adbusers"
    "kvm"
  ];

  environment.systemPackages =
    with pkgs;
    [
      jdk25
      lmstudio
      slack
      (buildNpmPackage {
        pname = "learnharness";
        version = "0-unstable-${inputs.learnharness.shortRev}";
        src = inputs.learnharness;
        npmDeps = importNpmLock { npmRoot = inputs.learnharness; };
        npmConfigHook = importNpmLock.npmConfigHook;
        nativeBuildInputs = [
          makeWrapper
          copyDesktopItems
        ];
        env = {
          ELECTRON_SKIP_BINARY_DOWNLOAD = 1;
          NEXT_TELEMETRY_DISABLED = 1;
        };
        postPatch = ''
          substituteInPlace tsconfig.json \
            --replace-fail '"node_modules",' '"node_modules", "plugins", "tests",'
          mkdir -p app/fonts
          cp ${jetbrains-mono}/share/fonts/truetype/JetBrainsMono\[wght\].ttf app/fonts/jetbrains-mono.ttf
          cp ${source-sans}/share/fonts/truetype/SourceSans3VF-Upright.ttf app/fonts/source-sans-3.ttf
          substituteInPlace app/layout.tsx \
            --replace-fail 'import { JetBrains_Mono, Source_Sans_3 } from "next/font/google";' \
                           'import localFont from "next/font/local";' \
            --replace-fail 'JetBrains_Mono({ subsets: ["latin"], variable: "--font-jetbrains" })' \
                           'localFont({ src: "./fonts/jetbrains-mono.ttf", variable: "--font-jetbrains", weight: "100 800", display: "swap" })' \
            --replace-fail 'Source_Sans_3({ subsets: ["latin"], variable: "--font-sans3" })' \
                           'localFont({ src: "./fonts/source-sans-3.ttf", variable: "--font-sans3", weight: "200 900", display: "swap" })'
        '';
        preBuild = lib.concatMapStrings (
          id:
          let
            root = "${inputs.learnharness}/plugins/${id}";
            package = lib.importJSON "${root}/package.json";
            lock = lib.importJSON "${root}/package-lock.json";
            modules = importNpmLock.buildNodeModules {
              inherit nodejs;
              package = package // {
                devDependencies = removeAttrs package.devDependencies [ "learnharness-plugin-api" ];
              };
              packageLock = lock // {
                packages =
                  removeAttrs lock.packages [
                    ".sdk"
                    "node_modules/learnharness-plugin-api"
                  ]
                  // {
                    "" = lock.packages."" // {
                      devDependencies = removeAttrs lock.packages."".devDependencies [ "learnharness-plugin-api" ];
                    };
                  };
              };
            };
          in
          ''
            cp -r --no-preserve=ownership ${modules}/node_modules plugins/${id}/node_modules
            chmod -R u+w plugins/${id}/node_modules
          ''
        ) (lib.importJSON "${inputs.learnharness}/core-plugins.json");
        postBuild = "node scripts/build-server.mjs";
        installPhase = ''
          runHook preInstall
          app=$out/share/learnharness
          mkdir -p $app/resources/server
          cp -r electron package.json node_modules $app/
          cp -r .next/standalone $app/resources/server/standalone
          cp electron/server-title-guard.cjs $app/resources/
          substituteInPlace $app/electron/main.cjs \
            --replace-fail 'process.resourcesPath' "\"$app/resources\""
          makeWrapper ${lib.getExe electron_44} $out/bin/learnharness \
            --add-flags $app \
            --set NODE_ENV production
          install -Dm444 build/icon.png $out/share/icons/hicolor/512x512/apps/learnharness.png
          runHook postInstall
        '';
        desktopItems = [
          (makeDesktopItem {
            name = "learnharness";
            desktopName = "LearnHarness";
            exec = "learnharness %U";
            icon = "learnharness";
            categories = [ "Education" ];
            startupWMClass = "learnharness";
          })
        ];
        meta.mainProgram = "learnharness";
      })
      (callPackage ../../pkgs/strata {
        src = inputs.strata-src;
        context = 131072;
        kvGrow = true;
      })
      (callPackage ../../pkgs/strata/qwen4.nix {
        src = inputs.strata-src;
      })
      (symlinkJoin {
        name = "prismlauncher";
        paths = [ prismlauncher ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = "wrapProgram $out/bin/prismlauncher --set __GL_THREADED_OPTIMIZATIONS 0";
      })
      libvirt
      kdiff3
      hardinfo2
      vlc
      wayland-utils
      wl-clipboard
      linuxKernel.packages.linux_zen.xone
      librewolf
      firefox
      signal-desktop
      qbittorrent
      lutris
      kitty
      vesktop
      cinny-desktop
      monero-gui
      feather
      cemu
      qemu
      quickemu
      ffmpeg
      (
        let
          whisper = whisper-cpp.override { cudaSupport = true; };
          ui = stdenvNoCC.mkDerivation {
            name = "whisper-captions-ui";
            dontUnpack = true;
            nativeBuildInputs = [
              wrapGAppsHook4
              gobject-introspection
            ];
            buildInputs = [
              gtk4
              gtk4-layer-shell
              (python3.withPackages (p: [
                p.pygobject3
                p.pycairo
              ]))
            ];
            src = writeText "whisper-captions-ui.py" ''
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

              WHISPER = "${whisper}/bin/whisper-stream"
              RECORD = "${pipewire}/bin/pw-record"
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
            '';
            installPhase = ''
              install -Dm755 $src $out/bin/whisper-captions-ui
            '';
            preFixup = ''
              gappsWrapperArgs+=(--set LD_PRELOAD ${gtk4-layer-shell}/lib/libgtk4-layer-shell.so)
            '';
          };
          toggle = writeShellApplication {
            name = "whisper-captions";
            runtimeInputs = [
              whisper
              ui
              curl
              gnused
              procps
              util-linux
            ];
            text = ''
              if pkill -f "whisper-stream -m .*ggml-large-v3-turbo"; then
                exit 0
              fi

              model="$HOME/.local/share/whisper/ggml-large-v3-turbo.bin"
              if [ ! -f "$model" ]; then
                mkdir -p "$(dirname "$model")"
                curl -L --fail -o "$model.part" https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-large-v3-turbo.bin
                mv "$model.part" "$model"
              fi

              source="''${1:-Interview Desktop Audio}"
              id=$( { whisper-stream -m /dev/null 2>&1 || true; } | sed -n "s/.*#\([0-9]*\): '$source'.*/\1/p")
              if [ -z "$id" ]; then
                echo "Audio source '$source' not found" >&2
                exit 1
              fi

              setsid -f whisper-captions-ui "$model" "$id"
            '';
          };
        in
        symlinkJoin {
          name = "whisper-captions";
          paths = [
            toggle
            (makeDesktopItem {
              name = "whisper-captions";
              desktopName = "Whisper Captions";
              comment = "Live captions of desktop audio";
              exec = "whisper-captions";
              icon = "media-record";
              categories = [ "AudioVideo" ];
            })
          ];
        }
      )
    ]
    ++ (with kdePackages; [
      discover
      kcalc
      kcharselect
      kclock
      kcolorchooser
      kolourpaint
      ksystemlog
      sddm-kcm
      isoimagewriter
      partitionmanager
    ])
    ++ map makeAutostartItem [
      {
        name = "mullvad-vpn";
        package = mullvad-vpn;
      }
      {
        name = "org.qbittorrent.qBittorrent";
        package = qbittorrent;
      }
    ];

  systemd.services.rclone-b2-sync = {
    description = "rclone encrypted sync to Backblaze B2";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];

    script = ''
      touch /var/lib/rclone-b2-sync/pending
      mkdir -p /run/rclone
      PASS=$(${rclone} obscure "${secrets.RCLONE_CRYPT_PASSWORD}")
      SALT=$(${rclone} obscure "${secrets.RCLONE_CRYPT_SALT}")

      cat > /run/rclone/rclone-b2.conf <<RCLONEEOF
      [b2]
      type = b2
      account = ${secrets.B2_ACCOUNT_ID}
      key = ${secrets.B2_ACCOUNT_KEY}

      [b2-crypt]
      type = crypt
      remote = b2:msi-backup-5d841ca7-4eac-455d-9f12-8ab57a33eb36
      filename_encryption = standard
      directory_name_encryption = true
      password = $PASS
      password2 = $SALT
      RCLONEEOF

      chmod 600 /run/rclone/rclone-b2.conf

      ${rclone} sync /home b2-crypt:home \
        --config /run/rclone/rclone-b2.conf --transfers 4 --log-level INFO

      rm -f /var/lib/rclone-b2-sync/pending
    '';

    unitConfig = {
      StartLimitIntervalSec = "1d";
      StartLimitBurst = 3;
    };

    serviceConfig = {
      Type = "oneshot";
      TimeoutStartSec = "36000";
      StateDirectory = "rclone-b2-sync";
      Restart = "on-failure";
      RestartSec = "30min";
    };
    restartIfChanged = false;
    stopIfChanged = false;
  };

  systemd.timers.rclone-b2-sync = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      Persistent = true;
    };
  };

  systemd.timers.rclone-b2-sync-resume = {
    wantedBy = [ "timers.target" ];
    unitConfig.ConditionPathExists = "/var/lib/rclone-b2-sync/pending";
    timerConfig = {
      OnBootSec = "5min";
      Unit = "rclone-b2-sync.service";
    };
  };
}
