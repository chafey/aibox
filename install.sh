#!/bin/sh
set -eu

# Publish a built basalt tree to a root-owned release dir for NixOS.
#
# Workflow after updating the submodule:
#   git submodule update --remote basalt
#   ./build.sh                        # in the nix-shell env (direnv)
#   basalt/bin/basalt doctor          # sanity check before publishing
#   sudo ./install.sh                 # run from the same (build) shell
#   nixos-rebuild switch <usual args> # this is what redeploys the service:
#   # modules/basalt-*.nix snapshot /opt/basalt/current into the Nix store.
#
# The published tree depends on store paths (CUDA, gcc libs, glibc, the
# venv's python) that nothing else keeps alive - the build shell only pulled
# them in transiently. install.sh registers indirect GC roots for them under
# /nix/var/nix/gcroots so nix-collect-garbage cannot break a published
# release. Roots are pruned together with old releases.
#
# sudo must run from the build shell so the store paths referenced by the
# fresh binaries actually exist; run "sudo -E ./install.sh" or pass
# PATH through if sudo resets it on your box.
#
# KEEP=<n> (default 2) = number of *older* releases to retain alongside the
# new one; KEEP=0 prunes all previous releases.

if [ "$(id -u)" -ne 0 ]; then
  echo "run with sudo: sudo ./install.sh" >&2
  exit 1
fi

root="$(cd "$(dirname "$0")" && pwd)"
src="$root/basalt"
keep="${KEEP:-2}"

if [ -n "$(git -C "$src" status --porcelain)" ]; then
  rev="$(git -C "$src" rev-parse --short HEAD)-dirty"
  echo "WARNING: basalt submodule has uncommitted changes; publishing as $rev" >&2
else
  rev="$(git -C "$src" rev-parse --short HEAD)"
fi
dest="/opt/basalt/$rev"

# Runtime set mirrors the basalt Dockerfile's final stage.
for d in bin serve tools data .venv; do
  [ -e "$src/$d" ] || { echo "missing $src/$d - run ./build.sh first" >&2; exit 1; }
done

if [ -e "$dest" ]; then
  echo "$dest already exists (rebuild of the same rev? sudo rm -rf $dest first)" >&2
  exit 1
fi

mkdir -p "$dest"
cp -r "$src/bin" "$src/serve" "$src/tools" "$src/data" "$src/.venv" "$dest/"
for f in pyproject.toml uv.lock LICENSE THIRD_PARTY_LICENSES; do
  if [ -f "$src/$f" ]; then
    cp "$src/$f" "$dest/"
  fi
done
printf 'source: %s\nrev: %s\ninstalled: %s\n' "$src" "$rev" "$(date -Iseconds)" > "$dest/VERSION"
chown -R --no-dereference root:root "$dest"
chmod -R a-w "$dest"

ln -sfn "$dest" /opt/basalt/current
echo "deployed $rev to $dest; /opt/basalt/current -> $dest"

# --- GC roots ---------------------------------------------------------------
# Root everything in /nix/store the published tree can reference: the venv
# interpreter (symlink target), and the store paths baked into RUNPATH of
# the shipped binaries and native modules (CUDA, gcc libs, glibc, BLAS...).
# Scanning raw ELFs for /nix/store/... strings covers RUNPATH, RPATH, and
# shebangs without needing readelf/ldd in the sudo environment.
roots="/nix/var/nix/gcroots/basalt-$rev"
rm -rf "$roots"
mkdir -p "$roots"

store_paths="$(
  {
    for f in "$dest"/bin/*; do
      if [ -f "$f" ]; then
        grep -haoE '/nix/store/[a-z0-9]{32}-[A-Za-z0-9._+-]+' "$f" || true
      fi
    done
    find "$dest/.venv" -type f \( -name '*.so' -o -name '*.so.*' \) \
      -exec grep -haoE '/nix/store/[a-z0-9]{32}-[A-Za-z0-9._+-]+' '{}' + || true
    readlink -f "$dest/.venv/bin/python" || true
  } | grep -oE '/nix/store/[a-z0-9]{32}-[A-Za-z0-9._+-]+' | sort -u
)"

count=0
for p in $store_paths; do
  if [ -e "$p" ]; then
    ln -s "$p" "$roots/$(basename "$p")"
    count=$((count + 1))
  else
    echo "warning: $rev references $p which is not in the store" >&2
  fi
done
echo "registered $count GC roots in $roots"

# --- retention --------------------------------------------------------------
# Prune releases older than the newest KEEP (current excluded; it is a
# symlink so find -P does not list it). Safe because each nixos-rebuild
# snapshots the tree into its own store path; the running service does not
# read /opt/basalt directly.
old=0
for dir in $(find /opt/basalt -mindepth 1 -maxdepth 1 -type d | xargs ls -1dt); do
  [ "$dir" = "$dest" ] && continue # never prune what we just installed
  name="$(basename "$dir")"
  old=$((old + 1))
  if [ "$old" -gt "$keep" ]; then
    rm -rf "$dir"
    rm -rf "/nix/var/nix/gcroots/basalt-$name"
    echo "pruned old release $dir"
  fi
done

echo "now run: nixos-rebuild switch (per host, from ~/src/nixos-config)"
