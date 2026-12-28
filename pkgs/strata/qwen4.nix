{
  lib,
  callPackage,
  src,
  writeShellApplication,
  cmake,
  ninja,
  zstd,
  cudaPackages_13,
  autoAddDriverRunpath,
  aria2,
  jq,
  coreutils,
  context ? 131072,
  port ? 8080,
  vramReserveMb ? 1536,
  effort ? "high",
  cudaArch ? "120",
}:

let
  cuda = cudaPackages_13;
  engine = callPackage ./engine.nix { inherit src; };
  python = "${engine.serverPython}/bin/python3";
  tools = "${engine}/share/strata/tools";
  repo = "https://huggingface.co/strata-engine/Qwen4-35B-A3B-Strata/resolve/main";
  model = "Qwen4-35B-A3B-Compact.strata";
  ple = "Qwen4-35B-A3B-PLE-Q4.gguf";
  mtp = "Qwen4-35B-A3B-MTP.strata";
  thinking = { off = "off"; }.${effort} or "on";

  q4lite = cuda.backendStdenv.mkDerivation {
    pname = "strata-q4-lite";
    version = "0-unstable-${src.shortRev}";

    inherit src;

    cmakeDir = "../engine/src/q4lite";

    nativeBuildInputs = [
      cmake
      ninja
      cuda.cuda_nvcc
      autoAddDriverRunpath
    ];

    buildInputs = [
      zstd
      cuda.cuda_cudart
      cuda.cccl
    ];

    cmakeFlags = [
      "-DQ4LITE_CUDA_ARCH=${cudaArch}"
      "-DQ4LITE_BW_Q4=ON"
      "-DCMAKE_CXX_FLAGS=-DSTRATA_GGUF_MAIN_DISABLED=1"
      "-DCMAKE_CUDA_COMPILER=${lib.getExe cuda.cuda_nvcc}"
    ];

    ninjaFlags = [ "strata-q4-lite" ];

    postPatch = ''
      substituteInPlace engine/src/kernels/cuda/kv_q8.cu \
        --replace-fail 'const uint16_t sbits = f16_from_f32(amax / (STRATA_KVF8_IS(fp8) ? kKvFp8Max : 127.0f));' \
                       'const uint16_t sbits = f16_from_f32(fminf(amax / (STRATA_KVF8_IS(fp8) ? kKvFp8Max : 127.0f), 65504.0f));'
    '';

    installPhase = ''
      runHook preInstall
      install -Dm755 strata-q4-lite $out/bin/strata-q4-lite
      runHook postInstall
    '';
  };
in
writeShellApplication {
  name = "strata-qwen4";
  runtimeInputs = [
    aria2
    jq
    coreutils
  ];
  text = ''
    data="''${STRATA_QWEN4_DATA:-''${XDG_DATA_HOME:-$HOME/.local/share}/strata-qwen4}"
    models="$data/models"
    tokraw="$data/tokenizer-hf"
    tok="$data/tokenizer"
    mkdir -p "$models" "$tokraw"

    fetch() {
      local dir="$1" name="$2" url="$3" size="$4" sha="$5" out="$1/$2"
      if [ -e "$out.done" ]; then return; fi
      echo "strata-qwen4: downloading $name"
      aria2c -c -x16 -s16 -k1M --max-tries=0 --retry-wait=5 --file-allocation=none \
        --console-log-level=warn --summary-interval=0 \
        -d "$dir" -o "$name" "$url"
      if [ "$(stat -c %s "$out")" != "$size" ]; then
        echo "strata-qwen4: $name has the wrong size, delete it and run again" >&2
        exit 1
      fi
      echo "strata-qwen4: checking $name"
      if [ "$(sha256sum "$out" | cut -d' ' -f1)" != "$sha" ]; then
        echo "strata-qwen4: $name has the wrong sha256, delete it and run again" >&2
        exit 1
      fi
      touch "$out.done"
    }
    fetch "$models" ${model} "${repo}/${model}" 11489329152 57bd0ebba1813cbbc0677803fe63ea35a09bb6131273da765a8a2dde979a4829
    fetch "$models" ${ple} "${repo}/${ple}" 11520226288 2d98fe1c307fa80497dfc5e10ac47afddee0154a210f420431fe51831cda2c60
    fetch "$models" ${mtp} "${repo}/Qwen4-35B-A3B-MTP-ptq-e45bb9529f2e.strata" 375226368 33251c4b0d37c7f1daae070c85d27636310a097a7353f5595f6e9114a4632248
    fetch "$tokraw" tokenizer.json "${repo}/tokenizer/tokenizer.json" 13305274 acfb8b5f1aefe5b6705cb33f4bd82e0525efcd6c26658f26a15397696983262e
    fetch "$tokraw" tokenizer_config.json "${repo}/tokenizer/tokenizer_config.json" 8645 316eca8075beddb07a7b31357de252d0a208b9e550d44ec723459e46c8dafda9
    fetch "$tokraw" chat_template.jinja "${repo}/tokenizer/chat_template.jinja" 11897 33d8fe1cbc49b3320af4afe54b00b9cb14dbf26745e2284fa601bbf46eb958e0
    fetch "$tokraw" generation_config.json "${repo}/tokenizer/generation_config.json" 201 fd7aeda4b1c5c23c80381ab32a06bde66a1da9a0266a3ae75eff7395c83a09fc

    if [ ! -e "$tok/vocab.json" ] || [ ! -e "$tok/chat_template.jinja" ]; then
      echo "strata-qwen4: preparing the tokenizer"
      ${python} -c 'import sys; sys.path.insert(0, sys.argv[1]); import strata_tokenizer; strata_tokenizer.extract_hf(sys.argv[2], sys.argv[3], pre="qwen35")' \
        ${tools} "$tokraw" "$data"
    fi

    config="$data/strata-qwen4-35b-a3b-compact.json"
    jq -n \
      --arg exe ${q4lite}/bin/strata-q4-lite \
      --arg data "$data" \
      --arg model "$models/${model}" \
      --arg ple "$models/${ple}" \
      --arg mtp "$models/${mtp}" \
      --arg tok "$tok" \
      --argjson port ${toString port} \
      '{
        exe: $exe,
        args: [
          "--model", $model,
          "--ple-gguf", $ple,
          "--max-ctx", "${toString context}",
          "--kv", "int8",
          "--vram-reserve", "${toString vramReserveMb}"
        ],
        cwd: $data,
        tokenizer: $tok,
        model_name: "qwen4-35b-a3b-compact",
        arch: "qwen4exp_q4_lite",
        log: ($data + "/strata.log"),
        port: $port,
        drafting: "off",
        effort: "${effort}",
        thinking: "${thinking}",
        ui_thinking_written: "${thinking}",
        qwen4_mtp: $mtp,
        qwen4_mtp_mode: "auto",
        fit_max_tokens: true
      }' > "$config"

    exec ${engine}/bin/strata-server --engine strata --config "$config" --host 127.0.0.1 --port ${toString port} --open "$@"
  '';
}
