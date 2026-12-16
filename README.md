# aibox

Local LLM setup for my AI box — this repo is the **build, publish, and
benchmark harness for [basalt](https://github.com/chafey/basalt)** (kept as a
git submodule).

- 9950X
- 128GB RAM
- RTX Pro 6000 MaxQ
- 2TB nVME
- Asus ProArt Creator x670e

The NixOS system configuration (modules, systemd units, firewall, open-webui,
litellm, ...) lives in [chafey/nixos-config](https://github.com/chafey/nixos-config)
(cloned to `~/src/nixos-config`). Its `modules/basalt-*.nix` snapshot
`/opt/basalt/current` into the Nix store, so this repo's only job is to build
basalt and publish it there via `install.sh`.

# TODO

- finish cloudflare tunnel (currently references a secret token in a manually created file)
- figure out how to handle secrets properly (cloudflare token, ssh keys, HF token)
- optimize bios settings
- add comfyui?  5090?
- remove docker?
- phase 2: build basalt as a real nix derivation here (flake/package.nix with
  cudaPackages + gcc13 + the -march=znver5 cmake flags). Then the /opt publish
  step, nix-ld pinning, and install.sh's GC-root bookkeeping all go away.

# Instructions

## BIOS Configuration

TODO

## Install NixOS

- Create 1GB Boot partition (FAT32)
- Create 128GB Swap partition
- Create root partion with remaining space

## Bootstrap the system

From the nixos-config repo (see its README). On the fresh install:

```bash
nix-shell -p git
git clone https://github.com/chafey/nixos-config.git ~/src/nixos-config
sudo ln -ifs ~/src/nixos-config/hosts/nixostr/bootstrap.nix /etc/nixos/configuration.nix
sudo nixos-rebuild switch --upgrade
sudo reboot -h now
```

NOTE - bootstrap.nix allows ssh using password so you can copy your key from
windows before disabling password auth (see nixos-config README for the ssh
key copy step; the real host config disables password auth).

## Pull aibox Repository

```bash
cd ~
git clone https://github.com/chafey/aibox.git
cd aibox

# ssh key for github (submodules + pushes)
ssh-keygen -t ed25519 -C "chafey@gmail.com"   # upload pubkey to github
git config --global user.email "chafey@gmail.com"
git config --global user.name "Chris Hafey"
git remote set-url origin git@github.com:chafey/aibox.git
```

## Enable direnv to load dependencies needed to build basalt

```bash
direnv allow
```

## Build basalt

```bash
git submodule update --init --recursive
./build.sh
```

## Verify basalt is working properly

```bash
basalt/bin/basalt doctor
basalt doctor: the NVIDIA driver 620.73.04 (CUDA 13.5)
basalt doctor: GPU 0 RTX PRO 6000 Blackwell Max-Q Workstation Edition (12.0)
basalt doctor: cuBLAS 13.10.0 (/nix/store/gqqz3qqqnnsm11x3451kpd60pgmrrwp6-cuda-merged-13.5/lib/libcublas.so.13)
basalt doctor: Python 3.12.16 (/home/chafey/aibox/basalt/.venv/bin/python) with the packages uv.lock pins
basalt doctor: port 8080 on 127.0.0.1 is free
basalt doctor: no problems found
```

## Publish basalt to the service

Run from the same (direnv'd build) shell so the store paths the binaries
reference are the fresh ones:

```bash
sudo ./install.sh
```

This copies the runtime tree to `/opt/basalt/<rev>` (root-owned,
read-only), repoints `/opt/basalt/current`, registers Nix GC roots for the
store paths baked into the binaries (CUDA, gcc libs, venv python), and prunes
releases older than the previous two (`KEEP=<n>` to change).

Then redeploy the service via nixos-config (the rebuild is what snapshots
`/opt/basalt/current` into the store and restarts basalt):

```bash
cd ~/src/nixos-config/hosts/nixostr
sudo ln -ifs ./configuration.nix /etc/nixos/configuration.nix
sudo nixos-rebuild switch
sudo reboot -h now
```

## Fetch models

Models live in `/srv/basalt/models` (root-owned, read-only to the service —
`ProtectHome=strict` means it can never see `~`). Download with:

```bash
export HF_TOKEN="GET FROM HUGGINGFACE"
./fetch-model.sh jesdga/Qwen3.8-Flash-Next-Basalt Qwen3.8-FN-NVFP4-DQ6_K.basalt
```

OPTIONAL:

```bash
./fetch-model.sh jesdga/Qwen4-35B-A3B-Basalt Qwen4-35B-A3B-NVFP4.basalt
```

## Manual runs and benchmarks

The scripts in `scripts/` run the freshly built binary from
`basalt/bin/` against models in `/srv/basalt/models` (stop the service first:
`./stop.sh`, inspect with `./log.sh`):

```bash
./scripts/runq38fn.sh      # ad-hoc serve using config/q38fn.json
./scripts/benchq38fn.sh    # basalt-bench submission
./scripts/benchds41.sh
```

## Update loop (after a basalt bump)

```bash
git submodule update --remote basalt
./build.sh
basalt/bin/basalt doctor
sudo ./install.sh
nixos-rebuild switch       # from ~/src/nixos-config/hosts/<host>
```
