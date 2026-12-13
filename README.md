# aibox
Local LLM Setup for my ai box

- 9950X
- 128GB RAM
- RTX Pro 6000 MaxQ
- 2TB nVME
- Asus ProArt Creator x670e

# TODO

- finish cloudflare tunnel (currently references a secret token in a manually created file)
- figure out how to handle secrets properly (for cloudflare token, ssh keys, etc)
- run basalt as a differnet user than chafey (nobody?) to improve security
- improve security (enable firewall, ?)
- optimize bios settings
- add comfyui?  5090?
- remove docker?
- consider moving shell.nix to configuration.nix?

# Instructions

## BIOS Configuration

TODO

## Install NixOS

- Create 1GB Boot partition (FAT32)
- Create 128GB Swap partition
- Create root partion with remaining space

## Pull aibox Repository

```bash
cd ~
nix-shell -p git
git clone https://github.com/chafey/aibox.git
```

## Update NixOS Configuration

```bash
sudo rm /etc/nixos/configuration.nix
sudo ln -ifs ~/aibox/nixconfig/configuration-init.nix /etc/nixos/configuration.nix 
sudo nixos-rebuild switch --upgrade
sudo reboot -h now
```
NOTE - configuration-init allows ssh using password so you can copy your key before disabling password auth

## Copy Your Local ssh key to nixosai
```powershell
ssh nixosai
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" | ssh chafey@nixosai "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
```
NOTE - From here on out you can ssh into the box from another machine

```powershell
ssh nixosai
```

## Create ssh key for nixosai
```bash
ssh-keygen -t ed25519 -C "chafey@gmail.com"
```
upload nixosai ssh key to github

## Configure git on nixosai
```bash
git config --global user.email "chafey@gmail.com"
git config --global user.name "Chris Hafey"
```

## Update git remote uri to use ssh
```bash
cd aibox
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

## Download Qwen38 Flash Next Model

```bash
mkdir models
export HF_TOKEN="GET FROM HUGGINGFACE"
hf download jesdga/Qwen3.8-Flash-Next-Basalt Qwen3.8-FN-NVFP4-DQ6_K.basalt --local-dir models
```

OPTIONAL: download qwen3-35b
```bash
hf download jesdga/Qwen4-35B-A3B-Basalt Qwen4-35B-A3B-NVFP4.basalt --local-dir models
```

## Update nix configuration

```bash
sudo ln -ifs ~/aibox/nixconfig/configuration.nix /etc/nixos/configuration.nix 
sudo nixos-rebuild switch
sudo reboot -h now
```

NOTES:
- This config enables basalt to run with qwen38 flash next on startup via systemd
- This config disables password ssh auth for security purposes, this is why we copied your local ssh key over above
