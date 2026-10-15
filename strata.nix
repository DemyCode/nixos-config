{
  callPackage,
  writeShellApplication,
  aria2,
  jq,
  coreutils,
  context ? 65536,
  port ? 8080,
  vramReserveMib ? 1500,
  adaptAsync ? false,
}:

let
  engine = callPackage ./strata-package.nix { };
  extraArgs = builtins.toJSON (if adaptAsync then [ "--adapt-async" "1" ] else [ ]);
  python = "${engine.serverPython}/bin/python3";
  tools = "${engine}/share/strata/tools";
  share = "${engine}/share/strata";
  repo = "https://huggingface.co/ISTA-DASLab/Qwen3.8-Flash-Next-GSQ-RCO-Coder-GGUF/resolve/5348543e0147355ac9cbcb031184a3546350988e/IQ1_M";
  shard1 = "Qwen3.8-Flash-Next-GSQ-RCO-IQ1_M-00001-of-00002.gguf";
  shard2 = "Qwen3.8-Flash-Next-GSQ-RCO-IQ1_M-00002-of-00002.gguf";
in
writeShellApplication {
  name = "strata";
  runtimeInputs = [
    aria2
    jq
    coreutils
  ];
  text = ''
    data="''${STRATA_DATA:-''${XDG_DATA_HOME:-$HOME/.local/share}/strata}"
    models="$data/models"
    pack="$data/pack"
    mtp="$data/mtp"
    rt="$mtp/rt"
    export STRATA_GGUF_PY=${engine.llama}/gguf-py
    mkdir -p "$models" "$pack" "$mtp"

    fetch() {
      local name="$1" size="$2" out="$models/$1"
      if [ -e "$out.done" ]; then return; fi
      echo "strata: downloading $name"
      aria2c -c -x16 -s16 -k1M --max-tries=0 --retry-wait=5 --file-allocation=none \
        --console-log-level=warn --summary-interval=0 \
        -d "$models" -o "$name" "${repo}/$name"
      if [ "$(stat -c %s "$out")" != "$size" ]; then
        echo "strata: $name has the wrong size, delete it and run again" >&2
        exit 1
      fi
      touch "$out.done"
    }
    fetch ${shard1} 29608446496
    fetch ${shard2} 28800138432

    if [ ! -e "$pack/native_experts.txt" ] || [ ! -e "$pack/tokenizer/vocab.json" ]; then
      echo "strata: building the pack"
      ${python} ${tools}/iq_pack.py --gguf "$models/${shard1}" --out "$pack"
    fi
    if [ ! -e "$pack/.experts-done" ]; then
      echo "strata: writing experts.bin for the low-RAM mode (~23 GB, once)"
      ${python} ${tools}/iq_pack.py --gguf "$models/${shard1}" --out "$pack" --experts-bin
      touch "$pack/.experts-done"
    fi

    if [ ! -e "$mtp/.done" ]; then
      echo "strata: preparing the MTP draft layer (~5 GB download, once)"
      ${python} ${tools}/mtp_fetch.py fetch --out "$mtp"
      ${python} ${tools}/mtp_pack.py --src "$mtp" --experts q2_0 --out "$mtp/mtp-q2_0.gguf"
      ${python} ${tools}/mtp_rt.py --gguf "$mtp/mtp-q2_0.gguf" --out "$rt"
      touch "$mtp/.done"
    fi
    install -m644 ${share}/data/draft_vocab.bin "$rt/draft_vocab.bin"

    config="$data/strata-coder.json"
    jq -n \
      --arg exe ${engine}/bin/strata \
      --arg data "$data" \
      --arg pack "$pack" \
      --arg native "$models/${shard1}" \
      --arg ple "$models/${shard2}" \
      --arg rt "$rt" \
      --argjson port ${toString port} \
      --argjson extra '${extraArgs}' \
      '{
        exe: $exe,
        args: [
          "--pack", $pack,
          "--native", $native,
          "--ple-gguf", $ple,
          "--expert-profile", "${share}/data/expert-profile-coder.bin",
          "--expert-cache", "auto",
          "--prefill", "auto",
          "--spec", "4",
          "--spec-min-p", "0.5",
          "--mtp", $rt,
          "--max-context", "${toString context}",
          "--kv", "int8",
          "--resident-experts",
          "--vram-reserve-mib", "${toString vramReserveMib}"
        ] + $extra,
        cwd: $data,
        tokenizer: ($pack + "/tokenizer"),
        model_name: "qwen3.8-flash-next-coder-iq1_m",
        log: ($data + "/strata.log"),
        fit_max_tokens: true,
        port: $port
      }' > "$config"

    exec ${engine}/bin/strata-server --engine strata --config "$config" --host 127.0.0.1 --port ${toString port} --open "$@"
  '';
}
