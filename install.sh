#!/bin/sh
set -eu

# Publish a built basalt tree to a root-owned release dir for NixOS.
#
# Workflow after updating the submodule:
#   git submodule update --remote basalt
#   ./build.sh
#   sudo ./install.sh
#   nixos-rebuild switch <usual args>   # this is what redeploys the service:
#   # modules/basalt-*.nix snapshot /opt/basalt/current into the Nix store.

if [ "$(id -u)" -ne 0 ]; then
  echo "run with sudo: sudo ./install.sh" >&2
  exit 1
fi

root="$(cd "$(dirname "$0")" && pwd)"
src="$root/basalt"
rev="$(git -C "$src" rev-parse --short HEAD)"
dest="/opt/basalt/$rev"

for d in bin serve data .venv; do
  [ -e "$src/$d" ] || { echo "missing $src/$d - run ./build.sh first" >&2; exit 1; }
done

if [ -e "$dest" ]; then
  echo "$dest already exists (rebuild of the same rev? sudo rm -rf $dest first)" >&2
  exit 1
fi

mkdir -p "$dest"
cp -r "$src/bin" "$src/serve" "$src/data" "$src/.venv" "$dest/"
printf 'source: %s\nrev: %s\ninstalled: %s\n' "$src" "$rev" "$(date -Iseconds)" > "$dest/VERSION"
chown -R root:root "$dest"
chmod -R a-w "$dest"

ln -sfn "$dest" /opt/basalt/current
echo "deployed $rev to $dest; /opt/basalt/current -> $dest"
echo "now run: nixos-rebuild switch (per host)"
