{
  lib,
  src,
  buildNpmPackage,
  importNpmLock,
  makeWrapper,
  copyDesktopItems,
  makeDesktopItem,
  jetbrains-mono,
  source-sans,
  nodejs,
  electron_44,
}:
buildNpmPackage {
  pname = "learnharness";
  version = "0-unstable-${src.shortRev}";
  inherit src;
  npmDeps = importNpmLock { npmRoot = src; };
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
      root = "${src}/plugins/${id}";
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
  ) (lib.importJSON "${src}/core-plugins.json");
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
}
