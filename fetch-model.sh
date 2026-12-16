#!/bin/sh
# Fetch a model into /srv/basalt/models, where the basalt service reads it.
#
# Downloads with the hf CLI as your user (so HF_TOKEN never touches root),
# then installs into the root-owned model dir as 0644 root:root so the
# service user (basalt) can read it but never modify it.
#
# usage: ./fetch-model.sh <hf-repo> <file>
#   ./fetch-model.sh jesdga/Qwen3.8-Flash-Next-Basalt Qwen3.8-FN-NVFP4-DQ6_K.basalt
#
# FORCE=1 overwrites an existing model in /srv/basalt/models.
set -eu

dest_dir=/srv/basalt/models
cache_dir="$(cd "$(dirname "$0")" && pwd)/models" # gitignored scratch

repo="${1:?usage: ./fetch-model.sh <hf-repo> <file>}"
file="${2:?usage: ./fetch-model.sh <hf-repo> <file>}"

if [ "$(id -u)" -eq 0 ]; then
  echo "run as your user (sudo is invoked for the install step)" >&2
  exit 1
fi

if [ -e "$dest_dir/$file" ] && [ "${FORCE:-0}" != 1 ]; then
  echo "$dest_dir/$file already exists (FORCE=1 to re-fetch)" >&2
  exit 1
fi

if [ -f "$cache_dir/$file" ]; then
  echo "using cached $cache_dir/$file (delete to re-download)"
else
  if ! command -v hf >/dev/null 2>&1; then
    echo "hf not found - run inside the build env (direnv allow)" >&2
    exit 1
  fi
  : "${HF_TOKEN:?set HF_TOKEN (huggingface.co -> settings -> access tokens) first}"
  mkdir -p "$cache_dir"
  hf download "$repo" "$file" --local-dir "$cache_dir"
fi

sudo mkdir -p "$dest_dir"
sudo install -m 0644 -o root -g root "$cache_dir/$file" "$dest_dir/$file"
rm -f "$cache_dir/$file" # avoid double-storing a 100GB file

echo "installed $dest_dir/$file:"
ls -l "$dest_dir/$file"
echo "restart the service to pick it up: sudo systemctl restart basalt"
