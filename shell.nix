{ pkgs ? import <nixpkgs> { config.allowUnfree = true; } }:

let
  # Use cudaPackages_13 if your nixpkgs default is still CUDA 12
  cuda = pkgs.cudaPackages_13 or pkgs.cudaPackages;
in
pkgs.mkShell {
  nativeBuildInputs = with pkgs; [
    cmake
    ninja
    gcc13
    git
    python312
    python3Packages.huggingface-hub
    uv
    cuda.cuda_nvcc
  ];

  buildInputs = with pkgs; [
    cuda.cudatoolkit
    cuda.cuda_cudart
    cuda.libcublas
    stdenv.cc.cc.lib
  ];

  shellHook = ''
    unset PYTHONPATH
    export UV_PYTHON=${pkgs.python312}/bin/python3.12
    export CC=${pkgs.gcc13}/bin/gcc
    export CXX=${pkgs.gcc13}/bin/g++
    export CUDAHOSTCXX=${pkgs.gcc13}/bin/g++
    export CUDA_PATH=${cuda.cudatoolkit}
    export LD_LIBRARY_PATH="/run/opengl-driver/lib:${pkgs.stdenv.cc.cc.lib}/lib:${cuda.cudatoolkit}/lib:${cuda.libcublas}/lib:$LD_LIBRARY_PATH"
  '';
}
