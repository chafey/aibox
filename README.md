# aibox
Local LLM Setup for my ai box

- 9950X
- 128GB RAM
- RTX Pro 6000 MaxQ
- 2TB nVME
- Asus ProArt Creator x670e

# Instructions

## BIOS Configuration

TODO

## Install NixOS

- Create 1GB Boot partition (FAT32)
- Create 128GB Swap partition
- Create root partion with remaining space

## Update nixos to latest
```bash
sudo nixos-rebuild switch --upgrade
sudo reboot -h now
```

## Pull repository

```bash
cd ~
nix-shell -p git
git clone https://github.com/chafey/aibox.git
cd aibox
```

## Update nix configuration

```bash
sudo rm /etc/nixos/configuration.nix
sudo rm /etc/nixos/hardware-configuration.nix
sudo ln -is ~/aibox/nixconfig/configuration-init.nix /etc/nixos/configuration.nix 
sudo ln -is ~/aibox/nixconfig/hardware-configuration.nix /etc/nixos/hardware-configuration.nix 
sudo nixos-rebuild switch
sudo reboot -h now
```

NOTE - From here on out you can ssh into the box from another machine
``
Get-Content "$env:USERPROFILE\.ssh\id_ed25519.pub" | ssh chafey@nixosai "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
``
## Setup build environment
```bash
cd aibox
direnv allow
```

## Build basalt
```bash
./build.sh
```

## Download Qwen38 Flash Next Model
```bash
export HF_TOKEN=TODO
hf download jesdga/Qwen4-35B-A3B-Basalt Qwen4-35B-A3B-NVFP4.basalt --local-dir models
hf download jesdga/Qwen3.8-FN-NVFP4-DQ6_K.basalt Qwen3.8-FN-NVFP4-DQ6_K.basalt --local-dir models

```

## Verify basalt is working properly
```bash
[chafey@nixosai:~/aibox]$ basalt/bin/basalt doctor
basalt doctor: the NVIDIA driver 620.73.04 (CUDA 13.5)
basalt doctor: GPU 0 RTX PRO 6000 Blackwell Max-Q Workstation Edition (12.0)
basalt doctor: cuBLAS 13.10.0 (/nix/store/gqqz3qqqnnsm11x3451kpd60pgmrrwp6-cuda-merged-13.5/lib/libcublas.so.13)
basalt doctor: Python 3.12.16 (/home/chafey/aibox/basalt/.venv/bin/python) with the packages uv.lock pins
basalt doctor: port 8080 on 127.0.0.1 is free
basalt doctor: no problems found

[chafey@nixosai:~/aibox]$ sudo systemctl start basalt
```

## Update nix configuration

```bash
sudo rm /etc/nixos/configuration.nix
sudo rm /etc/nixos/hardware-configuration.nix
sudo ln -is /etc/nixos/configuration.nix ~/aibox/configuration.nix
sudo ln -is /etc/nixos/hardware-configuration.nix ~/aibox/hardware-configuration.nix
sudo nixos-rebuild switch
sudo reboot -h now
```

## generate ssh key
```bash
ssh-keygen -t ed25519 -C "chafey@gmail.com"
```

Add ssh public key to github
