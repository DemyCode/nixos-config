{
  lib,
  stdenv,
  stdenvNoCC,
  rustPlatform,
  makeRustPlatform,
  rust-bin,
  llvmPackages,
  windows,
  directx-shader-compiler,
  fetchurl,
  fetchPnpmDeps,
  pnpm_10,
  pnpmConfigHook,
  nodejs,
  pkg-config,
  webkitgtk_4_1,
  libsoup_3,
  gtk3,
  glib-networking,
  openssl,
  cabextract,
  linkFarm,
  buildFHSEnv,
  gsettings-desktop-schemas,
  writeShellScript,
  makeDesktopItem,
  src,
  name,
  desktopName,
  program,
  launcherProgram,
  pnpmHash,
  app,
  environment,
}:

let
  version = (lib.importTOML "${src}/launcher/src-tauri/Cargo.toml").package.version;
  buildId = "${lib.substring 0 12 src.rev}-${src.lastModifiedDate}";

  toolchain = rust-bin.fromRustupToolchainFile "${src}/rust-toolchain.toml";
  windowsRust = makeRustPlatform {
    cargo = toolchain;
    rustc = toolchain;
  };
  target = "x86_64-pc-windows-msvc";
  sdk = windows.sdk;
  clang = llvmPackages.clang-unwrapped;
  clangFlags = lib.concatStringsSep " " [
    "--target=${target}"
    "-Wno-unused-command-line-argument"
    "-fuse-ld=lld-link"
    "/imsvc${sdk}/crt/include"
    "/imsvc${sdk}/sdk/include/ucrt"
    "/imsvc${sdk}/sdk/include/um"
    "/imsvc${sdk}/sdk/include/shared"
    "/imsvc${sdk}/sdk/include/winrt"
  ];

  gpuBuild = builtins.readFile "${src}/crates/larp-gpu/build.rs";
  captures = pattern: lib.filter lib.isList (builtins.split pattern gpuBuild);
  ffxCommit = lib.head (lib.head (captures ''const SDK: &str = "([0-9a-f]{40})"''));
  ffx = linkFarm "${name}-fidelityfx-sources" (
    map (file: {
      name = lib.last file;
      path = fetchurl {
        url = "https://raw.githubusercontent.com/GPUOpen-LibrariesAndSDKs/FidelityFX-SDK/${ffxCommit}/${lib.last file}";
        sha256 = lib.head file;
      };
    }) (captures ''// sha256: ([0-9a-f]{64})[^"]*"([^"]+)"'')
  );

  core = stdenv.mkDerivation {
    pname = "${name}-core";
    inherit version src;
    cargoDeps = windowsRust.importCargoLock { lockFile = "${src}/Cargo.lock"; };
    nativeBuildInputs = [
      windowsRust.cargoSetupHook
      toolchain
    ];
    env = {
      CC_x86_64_pc_windows_msvc = "${clang}/bin/clang-cl";
      CXX_x86_64_pc_windows_msvc = "${clang}/bin/clang-cl";
      AR_x86_64_pc_windows_msvc = "${llvmPackages.llvm}/bin/llvm-lib";
      CFLAGS_x86_64_pc_windows_msvc = clangFlags;
      CXXFLAGS_x86_64_pc_windows_msvc = clangFlags;
      CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_LINKER = "${llvmPackages.lld}/bin/lld-link";
      CARGO_TARGET_X86_64_PC_WINDOWS_MSVC_RUSTFLAGS = lib.concatStringsSep " " [
        "-Ctarget-cpu=x86-64-v3"
        "-Lnative=${sdk}/crt/lib/x64"
        "-Lnative=${sdk}/sdk/lib/um/x64"
        "-Lnative=${sdk}/sdk/lib/ucrt/x64"
      ];
      DXC = "${directx-shader-compiler}/bin/dxc";
      LARP_FFX_DIR = "${ffx}";
      VODKA_BUILD_ID = buildId;
    };
    buildPhase = ''
      runHook preBuild
      cargo build --frozen --release --target ${target} -p larp -j "$NIX_BUILD_CORES"
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm644 target/${target}/release/vodka.exe $out/${program}
      cp -r target/shader-replace $out/shader-replace
      grep -oE '[0-9a-f]{16}\.(compute|pixel|vertex|mesh)' crates/larp-gpu/src/retired_shaders.rs | while read -r stem; do
        rm -f $out/shader-replace/$stem.*
      done
      install -Dm755 -t $out/linux linux/run.sh linux/setup.sh linux/common.sh
      install -Dm644 -t $out/linux linux/README.md
      install -Dm644 -t $out LICENSE README.md CHANGELOG.md
      install -Dm644 launcher/src/fonts/OFL.txt $out/licenses/launcher-font-OFL.txt
      install -Dm644 crates/larp-gpu/d3d12ma/LICENSE.txt $out/licenses/D3D12MA-LICENSE.txt
      install -Dm644 crates/larp-gpu/d3d12ma/NOTICES.txt $out/licenses/D3D12MA-NOTICES.txt
      install -Dm644 crates/larp-gpu/src/nis/LICENSE.txt $out/licenses/NIS-LICENSE.txt
      install -Dm644 crates/larp-ultrawide/CREDITS.txt $out/licenses/VI-Ultrawide-CREDITS.txt
      runHook postInstall
    '';
    dontFixup = true;
  };

  launcher = rustPlatform.buildRustPackage {
    pname = "${name}-launcher";
    inherit version src;
    cargoRoot = "launcher/src-tauri";
    buildAndTestSubdir = "launcher/src-tauri";
    cargoLock.lockFile = "${src}/launcher/src-tauri/Cargo.lock";
    postPatch = ''
      sed -i '/^storeDir:/d' launcher/pnpm-workspace.yaml
      pack=$(
        cd ${core}/shader-replace
        find . -type f -printf '%P\n' | LC_ALL=C sort | while read -r file; do
          printf '%s\0' "$file"
          printf "$(sha256sum "$file" | cut -c1-64 | sed 's/../\\x&/g')"
        done | sha256sum | cut -c1-64
      )
      sed -i -E "s/(const SHADER_PACK_SHA256: &str = \")[0-9a-f]{64}/\1$pack/" launcher/src-tauri/src/pcsetup.rs
      grep -q "$pack" launcher/src-tauri/src/pcsetup.rs
    '';
    pnpmRoot = "launcher";
    pnpmDeps = fetchPnpmDeps {
      pname = "${name}-launcher";
      inherit version src;
      postPatch = ''
        sed -i '/^storeDir:/d' launcher/pnpm-workspace.yaml
        cd launcher
      '';
      pnpm = pnpm_10;
      fetcherVersion = 5;
      hash = pnpmHash;
    };
    nativeBuildInputs = [
      nodejs
      pnpmConfigHook
      pnpm_10
      pkg-config
    ];
    buildInputs = [
      webkitgtk_4_1
      libsoup_3
      gtk3
      glib-networking
      openssl
    ];
    env = {
      OPENSSL_NO_VENDOR = 1;
      VODKA_SOURCE_COMMIT = src.rev;
      VODKA_BUILD_ID = buildId;
    };
    preBuild = "pnpm --dir launcher build";
    doCheck = false;
  };

  shaderCompiler = fetchurl {
    url = "https://download.microsoft.com/download/38ab8f6d-3676-4860-ae84-3361308b9d7f/KIT_BUNDLE_WINDOWSSDK_MEDIACREATION/Installers/61d57a7a82309cd161a854a6f4619e52.cab";
    hash = "sha256-2VHx7vwFFkPtKKC6i+6AQJe7nW5+4wnVwb4E+CcsBIY=";
  };

  files = stdenvNoCC.mkDerivation {
    pname = "${name}-files";
    inherit version;
    dontUnpack = true;
    dontFixup = true;
    nativeBuildInputs = [ cabextract ];
    installPhase = ''
      cp -r --no-preserve=mode ${core} $out
      cabextract -q -L -F fil3585cb2ea5db13cc0838f8d06b5c9679 -d . ${shaderCompiler}
      echo "3e56c1a0867aa04cbca948b3664fcac5d51275865cd044a45a3fd6ce636ee914  fil3585cb2ea5db13cc0838f8d06b5c9679" | sha256sum -c
      install -m644 fil3585cb2ea5db13cc0838f8d06b5c9679 $out/d3dcompiler_47.dll
      install -m755 ${launcher}/bin/larp-launcher $out/${launcherProgram}
    '';
  };

  desktopItem = makeDesktopItem {
    inherit name desktopName;
    exec = name;
    icon = name;
    categories = [ "Game" ];
    startupWMClass = launcherProgram;
  };
in
buildFHSEnv {
  inherit name;
  targetPkgs =
    p: with p; [
      umu-launcher
      vulkan-tools
      vulkan-loader
      xdg-utils
      bash
      coreutils
      findutils
      gnugrep
      gnused
      gawk
      which
      curl
      cabextract
    ];
  profile = ''
    export XDG_DATA_DIRS="${gsettings-desktop-schemas}/share/gsettings-schemas/${gsettings-desktop-schemas.name}:${gtk3}/share/gsettings-schemas/${gtk3.name}:''${XDG_DATA_DIRS:-/usr/share}"
    export GIO_EXTRA_MODULES="${glib-networking}/lib/gio/modules"
    export WEBKIT_DISABLE_DMABUF_RENDERER=1
    export __GL_SHADER_DISK_CACHE_SIZE=12884901888
    export __GL_SHADER_DISK_CACHE_SKIP_CLEANUP=1
  '';
  runScript = writeShellScript name ''
    app="${app}"
    mkdir -p "$app"
    ${environment}
    if [ "$(cat "$app/.nix-package" 2>/dev/null)" != "${files}" ]; then
      rm -rf "$app/linux" "$app/shader-replace" "$app/licenses"
      cp -rf --no-preserve=mode,ownership ${files}/. "$app/"
      chmod +x "$app/${launcherProgram}" "$app"/linux/*.sh
      echo "${files}" > "$app/.nix-package"
    fi
    exec "$app/${launcherProgram}" "$@"
  '';
  extraInstallCommands = ''
    install -Dm444 ${src}/launcher/src-tauri/icons/icon.png $out/share/icons/hicolor/256x256/apps/${name}.png
    install -Dm444 ${desktopItem}/share/applications/${name}.desktop $out/share/applications/${name}.desktop
  '';
  passthru = {
    inherit
      core
      launcher
      files
      ffx
      ;
  };
}
