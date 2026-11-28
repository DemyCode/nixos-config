{
  lib,
  stdenv,
  cmake,
  pkg-config,
  makeWrapper,
  python3,
  cudaPackages_13,
  autoAddDriverRunpath,
  src,
  cudaArch ? "120",
}:

let
  cuda = cudaPackages_13;

  serverPython = python3.withPackages (
    ps: with ps; [
      jinja2
      regex
      pillow
      psutil
      numpy
      pyyaml
      tqdm
      requests
    ]
  );
in
cuda.backendStdenv.mkDerivation (finalAttrs: {
  pname = "strata";
  version = "0-unstable-${src.shortRev}";

  inherit src;

  cmakeDir = "../engine";

  nativeBuildInputs = [
    cmake
    pkg-config
    makeWrapper
    cuda.cuda_nvcc
    autoAddDriverRunpath
  ];

  buildInputs = [
    cuda.cuda_cudart
    cuda.cccl
    cuda.libcublas
  ];

  cmakeFlags = [
    "-DSTRATA_ENABLE_CUDA=ON"
    "-DSTRATA_ENABLE_HIP=OFF"
    "-DSTRATA_BUILD_TESTS=OFF"
    "-DCMAKE_CUDA_ARCHITECTURES=${cudaArch}"
    "-DCMAKE_CUDA_COMPILER=${lib.getExe cuda.cuda_nvcc}"
  ];

  postPatch = ''
    substituteInPlace engine/src/kernels/cuda/kv_q8.cu \
      --replace-fail 'const uint16_t sbits = f16_from_f32(amax / 127.0f);' \
                     'const uint16_t sbits = f16_from_f32(fabsf(amax / 127.0f) > 65504.0f ? (amax < 0.0f ? -65504.0f : 65504.0f) : amax / 127.0f);'

    substituteInPlace engine/src/prefill/kernels.cu \
      --replace-fail 'const uint16_t sb = hf(amax / 127.0f);' \
                     'const uint16_t sb = hf_sat(amax / 127.0f);'

    # 4560d03: pinned.cu (strata_core) now calls strata::kernels::cpu::expert_layout() for the
    # NUMA arena slices, but only strata_engine links strata_kernels_cpu (which defines it) —
    # every other consumer of strata_core (strata-load/overlap/concurrent, the pinned_* and
    # graph tests) dies at link time with an undefined reference. Hang the edge on strata_core
    # itself so all consumers get it; no cycle (strata_kernels_cpu only pulls Threads, and
    # strata_quant pulls nothing).
    substituteInPlace engine/cmake/strata_gpu_engine.cmake \
      --replace-fail 'target_link_libraries(strata_core PUBLIC strata_plan strata_warnings' \
        'target_link_libraries(strata_core PUBLIC strata_plan strata_warnings strata_kernels_cpu'
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/share/strata
    install -Dm755 strata $out/bin/strata
    cp -r ${finalAttrs.src}/terminal/{serve,tools,data,strata_control,strata_cli} $out/share/strata/
    mkdir -p $out/share/strata/third_party
    cp -r ${finalAttrs.src}/engine/third_party/strata-gguf-py $out/share/strata/third_party/

    substituteInPlace $out/share/strata/serve/server.py \
      --replace-fail \
        'error = {"type": kind, **({"code": code} if code else {}), "message": message}' \
        'error = {"type": kind, **({"code": code} if code else {}), "message": ("server error: " + message) if kind == "server_error" else message}'

    makeWrapper ${serverPython}/bin/python3 $out/bin/strata-server \
      --add-flags "-m serve.server" \
      --set PYTHONPATH "$out/share/strata"
    runHook postInstall
  '';

  passthru = {
    inherit serverPython;
  };

  meta = {
    description = "Strata: run Qwen3.8-Flash-Next across GPU VRAM, RAM and CPU (CUDA)";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "strata-server";
  };
})
