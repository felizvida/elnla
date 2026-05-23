#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

pubspec_full_version="$(awk '/^version:/ {print $2}' pubspec.yaml)"
pubspec_version="$(printf '%s' "$pubspec_full_version" | cut -d+ -f1)"
pubspec_build_number="$(printf '%s' "$pubspec_full_version" | cut -s -d+ -f2)"
version="${1:-$pubspec_version}"
build_number="${2:-${pubspec_build_number:-1}}"
app_path="build/macos/Build/Products/Release/BenchVault.app"
dist_dir="dist/releases/v${version}"
zip_name="BenchVault-macOS-v${version}-prerelease.zip"
checksum_name="SHA256SUMS-macOS.txt"

flutter build macos --build-name "$version" --build-number "$build_number"

rm -rf "$dist_dir"
mkdir -p "$dist_dir"
ditto -c -k --keepParent "$app_path" "$dist_dir/$zip_name"
shasum -a 256 "$dist_dir/$zip_name" > "$dist_dir/$checksum_name"

echo "$dist_dir/$zip_name"
cat "$dist_dir/$checksum_name"
