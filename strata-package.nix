{
  lib,
  stdenv,
  fetchFromGitHub,
  cmake,
  pkg-config,
  makeWrapper,
  python3,
  cudaPackages_13,
  autoAddDriverRunpath,
  cudaArch ? "120",
}:

let
  cuda = cudaPackages_13;

  llama = fetchFromGitHub {
    owner = "ggml-org";
    repo = "llama.cpp";
    rev = "3cf03257f219afbe7334045ff7c6a06ac68c627d";
    hash = "sha256-SRGoXa+4ACBCB3eaG9XFYhMN1i0FyPEy9Rrer+dFGYI=";
  };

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
  version = "0.1.40.4";

  src = fetchFromGitHub {
    owner = "Niko1221";
    repo = "Strata";
    rev = "6674a0065fb96bacde33e3eb10f91a1df86f95f2";
    hash = "sha256-F9e6Uq92DA9L1WTTrfPaVjQsNCLZACAQJ+g3CYYocmo=";
  };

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
    "-DSTRATA_GGML_DIR=${llama}"
    "-DCMAKE_CUDA_ARCHITECTURES=${cudaArch}"
    "-DCMAKE_CUDA_COMPILER=${lib.getExe cuda.cuda_nvcc}"
  ];

  patches = [ ./strata-nan-guard.diff ];

  postPatch = ''
    substituteInPlace src/kernels/cuda/iq_kernels.cu \
      --replace-fail 'const float d = amax / 127.0f;' \
                     'const float d = q8_1_finite(amax / 127.0f);' \
      --replace-fail 'const int8_t q = amax == 0.0f ? 0 : roundf(xi / d);' \
                     'const int8_t q = q8_1_quant(xi, d, amax);' \
      --replace-fail 'if (iqs == 0) y[ib].ds = make_half2(d, sum);' \
                     'if (iqs == 0) y[ib].ds = q8_1_ds(d, sum);'

    substituteInPlace src/kernels/cuda/kv_q8.cu \
      --replace-fail 'const uint16_t sbits = f16_from_f32(amax / 127.0f);' \
                     'const uint16_t sbits = f16_from_f32(fabsf(amax / 127.0f) > 65504.0f ? (amax < 0.0f ? -65504.0f : 65504.0f) : amax / 127.0f);'

    substituteInPlace src/prefill/kernels.cu \
      --replace-fail 'const uint16_t sb = hf(amax / 127.0f);' \
                     'const uint16_t sb = hf_sat(amax / 127.0f);'
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin $out/share/strata
    install -Dm755 strata $out/bin/strata
    cp -r ${finalAttrs.src}/serve ${finalAttrs.src}/tools ${finalAttrs.src}/data $out/share/strata/

    substituteInPlace $out/share/strata/serve/server.py \
      --replace-fail \
        'err = {"error": {"type": "server_error", "message": f"{e}; the next request restarts it"}}' \
        'err = {"error": {"type": "server_error", "message": f"server error: {e}; the next request restarts it"}}' \
      --replace-fail \
        'err = {"error": {"type": "server_error", "message": str(e)}}   # headers are sent, so no 400 now' \
        'err = {"error": {"type": "server_error", "message": "server error: " + str(e)}}   # headers are sent, so no 400 now'

    makeWrapper ${serverPython}/bin/python3 $out/bin/strata-server \
      --add-flags "-m serve.server" \
      --set PYTHONPATH "$out/share/strata"
    runHook postInstall
  '';

  passthru = {
    inherit llama serverPython;
  };

  meta = {
    description = "Strata: run Qwen3.8-Flash-Next across GPU VRAM, RAM and CPU (CUDA)";
    homepage = "https://github.com/Niko1221/Strata";
    license = lib.licenses.mit;
    platforms = [ "x86_64-linux" ];
    mainProgram = "strata-server";
  };
})
