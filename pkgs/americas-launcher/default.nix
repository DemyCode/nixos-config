{
  lib,
  src,
  buildDotnetModule,
  dotnetCorePackages,
  buildFHSEnv,
  appimageTools,
  fontconfig,
  libGL,
  libx11,
  libice,
  libsm,
  libxi,
  libxcursor,
  libxext,
  libxrandr,
}:
let
  pname = "americas-launcher";
  version = lib.head (
    lib.head (
      lib.filter lib.isList (
        builtins.split "<Version>([^<]+)</Version>" (
          builtins.readFile "${src}/src/AmericasLauncher/AmericasLauncher.csproj"
        )
      )
    )
  );
  launcher = buildDotnetModule {
    pname = "${pname}-unwrapped";
    inherit version src;
    projectFile = "src/AmericasLauncher.Linux/AmericasLauncher.Linux.csproj";
    nugetDeps = ./deps.json;
    dotnet-sdk = dotnetCorePackages.sdk_10_0;
    dotnet-runtime = dotnetCorePackages.runtime_10_0;
    executables = [ "AmericasLauncher" ];
    runtimeDeps = [
      fontconfig
      libGL
      libx11
      libice
      libsm
      libxi
      libxcursor
      libxext
      libxrandr
    ];
  };
in
buildFHSEnv (
  appimageTools.defaultFhsEnvArgs
  // {
    inherit pname version;
    runScript = "${launcher}/bin/AmericasLauncher";
    targetPkgs =
      p:
      appimageTools.defaultFhsEnvArgs.targetPkgs p
      ++ (with p; [
        git
        clang
        (runCommand "clang-cl" { } ''
          mkdir -p $out/bin
          ln -s ${llvmPackages.clang-unwrapped}/bin/clang-cl $out/bin/clang-cl
        '')
        lld
        llvm
        rustup
        umu-launcher
        winetricks
        python3
        vulkan-loader
        icu
        openssl
      ]);
    extraInstallCommands = ''
      install -Dm444 ${src}/packaging/linux/americas-launcher.desktop $out/share/applications/americas-launcher.desktop
      substituteInPlace $out/share/applications/americas-launcher.desktop \
        --replace-fail 'Exec=AmericasLauncher' 'Exec=americas-launcher'
      install -Dm444 ${src}/src/AmericasLauncher/assets/logo.png $out/share/icons/hicolor/256x256/apps/americas-launcher.png
    '';
  }
)
