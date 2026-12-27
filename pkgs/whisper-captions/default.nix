{
  stdenvNoCC,
  whisper-cpp,
  wrapGAppsHook4,
  gobject-introspection,
  gtk4,
  gtk4-layer-shell,
  python3,
  pipewire,
  replaceVars,
  writeShellApplication,
  curl,
  gnused,
  procps,
  util-linux,
  symlinkJoin,
  makeDesktopItem,
}:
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
    src = replaceVars ./whisper-captions-ui.py {
      whisperStream = "${whisper}/bin/whisper-stream";
      pwRecord = "${pipewire}/bin/pw-record";
    };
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
