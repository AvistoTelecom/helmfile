#!/bin/sh
# pre-commit / prek entry of the render-manifests hook: runs the released helmfile-render-manifests
# binary of VERSION (downloaded once, checksum-verified, then cached) instead of building helmfile
# from source, which takes ~8Gi of disk and minutes on every cold cache.
set -eu

# render-manifests-<helmfile version of this fork>-<n>, same as the release tag (the release
# workflow refuses a mismatch).
VERSION="render-manifests-v1.8.2-1"
BASE_URL="${HELMFILE_RENDER_MANIFESTS_BASE_URL:-https://github.com/AvistoTelecom/helmfile/releases/download}"

os=$(uname -s | tr '[:upper:]' '[:lower:]')
case "$(uname -m)" in
  x86_64 | amd64) arch=amd64 ;;
  aarch64 | arm64) arch=arm64 ;;
  *) echo "render-manifests: unsupported architecture $(uname -m)" >&2; exit 1 ;;
esac
case "$os" in
  linux | darwin) ;;
  *) echo "render-manifests: unsupported OS $os" >&2; exit 1 ;;
esac

asset="helmfile-render-manifests_${os}_${arch}"
# prek / pre-commit homes are cached in CI by the pre-commit components.
cache="${HELMFILE_RENDER_MANIFESTS_CACHE:-${PREK_HOME:-${PRE_COMMIT_HOME:-${XDG_CACHE_HOME:-$HOME/.cache}/pre-commit}}/helmfile-render-manifests}/${VERSION}"
bin="${cache}/${asset}"

if [ ! -x "$bin" ]; then
  mkdir -p "$cache"
  tmp=$(mktemp -d "${cache}/.download.XXXXXX")
  trap 'rm -rf "$tmp"' EXIT
  fetch() {
    if command -v curl >/dev/null 2>&1; then curl -fsSL -o "$2" "$1"; else wget -q -O "$2" "$1"; fi
  }
  fetch "${BASE_URL}/${VERSION}/${asset}" "${tmp}/${asset}"
  fetch "${BASE_URL}/${VERSION}/checksums.txt" "${tmp}/checksums.txt"
  expected=$(awk -v f="$asset" '$2 == f { print $1 }' "${tmp}/checksums.txt")
  if command -v sha256sum >/dev/null 2>&1; then
    actual=$(sha256sum "${tmp}/${asset}" | awk '{ print $1 }')
  else
    actual=$(shasum -a 256 "${tmp}/${asset}" | awk '{ print $1 }')
  fi
  if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
    echo "render-manifests: checksum mismatch for ${asset} ${VERSION}" >&2
    exit 1
  fi
  chmod +x "${tmp}/${asset}"
  # atomic: hooks of several environments may download at the same time
  mv -f "${tmp}/${asset}" "$bin"
  rm -rf "$tmp" # exec below skips the EXIT trap
  trap - EXIT
fi

exec "$bin" "$@"
