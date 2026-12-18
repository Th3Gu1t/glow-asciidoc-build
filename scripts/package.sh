#!/usr/bin/env bash
# Packages the output of the Dockerfile, one directory per platform such as
# dist/linux_arm_v7, into archives named as glow's own releases, without the
# version so that the latest release's assets keep the same URLs:
# glow_Linux_x86_64.tar.gz, glow_Windows_x86_64.zip… and writes
# checksums.txt next to them.
#
# Usage: scripts/package.sh <dist> <out>
set -euo pipefail

dist=$(realpath "$1")
mkdir -p "$2"
out=$(realpath "$2")

for dir in "$dist"/*/; do
	platform=$(basename "$dir")
	IFS=_ read -r os arch variant <<<"$platform"
	case $arch in
	amd64) arch=x86_64 ;;
	386) arch=i386 ;;
	arm) arch=arm${variant} ;;
	esac
	name="glow_${os^}_${arch}"

	tmp=$(mktemp -d)
	cp -r "$dir" "$tmp/$name"
	if [[ $os == windows ]]; then
		(cd "$tmp" && zip -q -r "$out/$name.zip" "$name")
	else
		tar -C "$tmp" -czf "$out/$name.tar.gz" "$name"
	fi
	rm -rf "$tmp"
	echo "$name"
done

cd "$out"
sha256sum glow_* >checksums.txt
