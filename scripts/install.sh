#!/usr/bin/env bash
# Downloads the mirops CLI release for this runner, verifies its checksum and adds it to the PATH.
set -euo pipefail

repo="miropshq/mirops-cli"
version="${MIROPS_ACTION_VERSION:-latest}"

case "${RUNNER_OS:-$(uname -s)}" in
  Linux) os=linux ;;
  macOS | Darwin) os=darwin ;;
  Windows) os=windows ;;
  *) echo "::error title=mirops::Unsupported runner OS: ${RUNNER_OS:-$(uname -s)}"; exit 1 ;;
esac
case "${RUNNER_ARCH:-$(uname -m)}" in
  X64 | x86_64 | amd64) arch=amd64 ;;
  ARM64 | arm64 | aarch64) arch=arm64 ;;
  *) echo "::error title=mirops::Unsupported runner architecture: ${RUNNER_ARCH:-$(uname -m)}"; exit 1 ;;
esac

asset="mirops-${os}-${arch}"
binary="mirops"
if [ "$os" = windows ]; then
  if [ "$arch" != amd64 ]; then
    echo "::error title=mirops::The mirops CLI is published for Windows on amd64 only"; exit 1
  fi
  asset="${asset}.exe"
  binary="mirops.exe"
fi

if [ "$version" = latest ] || [ -z "$version" ]; then
  base="https://github.com/${repo}/releases/latest/download"
else
  version="v${version#v}"
  base="https://github.com/${repo}/releases/download/${version}"
fi

dir="${RUNNER_TEMP:-$(mktemp -d)}/mirops-cli-${version}"
mkdir -p "$dir"
cd "$dir"

fetch() { curl -fsSL --retry 3 --retry-delay 2 -o "$2" "$1"; }
if ! fetch "${base}/${asset}" "$asset" || ! fetch "${base}/checksums.txt" checksums.txt; then
  echo "::error title=mirops::Couldn't download ${asset} for mirops ${version} — check that the version exists at https://github.com/${repo}/releases"
  exit 1
fi

expected="$(awk -v f="$asset" '$2 == f || $2 == "*"f { print $1 }' checksums.txt)"
if command -v sha256sum >/dev/null 2>&1; then
  actual="$(sha256sum "$asset" | awk '{ print $1 }')"
else
  actual="$(shasum -a 256 "$asset" | awk '{ print $1 }')"
fi
if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
  echo "::error title=mirops::Checksum mismatch for ${asset} (expected ${expected:-none}, got ${actual})"
  exit 1
fi

mv "$asset" "$binary"
chmod +x "$binary"
path_dir="$(pwd)"
if [ "$os" = windows ] && command -v cygpath >/dev/null 2>&1; then path_dir="$(cygpath -w "$path_dir")"; fi
echo "$path_dir" >> "$GITHUB_PATH"

installed="$("./$binary" --version | awk '{ print $NF }')"
echo "version=${installed}" >> "$GITHUB_OUTPUT"
echo "Installed mirops ${installed} (${asset}, checksum verified)"
