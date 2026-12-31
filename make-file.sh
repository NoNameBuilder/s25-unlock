#!/bin/sh
# make-file.sh: build toolsfv-S5AYG2.bin for Galaxy S25 SM-S931B using standard CLI tools.
#
# Input: Samsung's S5AYG2 BL zip/tar.md5, abl.elf.lz4, or abl.elf.
# Output: toolsfv-S5AYG2.bin in the current folder, only if the result matches
# the expected size and SHA-256 exactly.
#
# Tools used: unzip, tar, lz4, dd, head, wc, sha256sum, cmp, od, mktemp.

set -eu

ABL_SIZE=2470200
ABL_SHA=b8c48e68f37ce3a1d33c28566d270ec4ddd41501b72538b4f8b43d72bfe03a36
VOL_SHA=a45650773a39962a3fd855a6d90dcff218a9cd8fd3ee9a393df9dd389dd2bec3
OUT_NAME=toolsfv-S5AYG2.bin
OUT_SIZE=766976
OUT_SHA=4a8b142e4282e71847ceece702a87198a727a2c629e5ee8f22f9c5e56b469e69

die() {
  printf '%s\n' "$*" >&2
  exit 1
}

need() {
  command -v "$1" >/dev/null 2>&1 || die "missing command: $1"
}

for c in unzip tar lz4 dd head wc sha256sum cmp od mktemp; do
  need "$c"
done

[ "$#" -eq 1 ] || die "usage: sh make-file.sh <S5AYG2 BL zip|tar.md5|abl.elf.lz4|abl.elf>"
in=$1
[ -f "$in" ] || die "no such file: $in"

T=$(mktemp -d "${TMPDIR:-/tmp}/make-file.XXXXXX") || die "cannot make a temporary folder"
trap 'rm -rf "$T"' EXIT HUP INT TERM

magic4() {
  head -c 4 "$1" 2>/dev/null | od -An -tx1 | tr -d ' \n'
}

# Get abl.elf (or abl.elf.lz4) out of the input.
kind=$(magic4 "$in")
if [ "$kind" = 504b0304 ]; then
  unzip -Z1 "$in" > "$T/zip-list" || die "$in is not a readable zip"
  grep -Ei '(^|/)BL_[^/]*\.(tar\.md5|tar)$' "$T/zip-list" > "$T/bl-list" || true
  if [ -s "$T/bl-list" ]; then
    list=$T/bl-list
  else
    grep -Ei '\.(tar\.md5|tar)$' "$T/zip-list" > "$T/tar-list" || true
    list=$T/tar-list
  fi
  n=$(wc -l < "$list" | tr -d ' ')
  [ "$n" -eq 1 ] || die "$in must hold exactly one BL tar package (found $n)"
  member=$(sed -n '1p' "$list")
  unzip -p "$in" "$member" | tar -xOf - abl.elf.lz4 > "$T/abl.lz4" || die "$in holds no abl.elf.lz4"
  lz4 -dc "$T/abl.lz4" > "$T/abl.elf" || die "abl.elf.lz4 did not decompress"
elif [ "$(head -c 512 "$in" | od -An -tx1 -j 257 -N 5 | tr -d ' \n')" = 7573746172 ]; then
  tar -xOf "$in" abl.elf.lz4 > "$T/abl.lz4" || die "$in holds no abl.elf.lz4"
  lz4 -dc "$T/abl.lz4" > "$T/abl.elf" || die "abl.elf.lz4 did not decompress"
elif [ "$kind" = 7f454c46 ]; then
  cp "$in" "$T/abl.elf"
else
  lz4 -dc "$in" > "$T/abl.elf" || die "$in is not a zip, tar, ELF, or lz4 file"
fi

[ "$(magic4 "$T/abl.elf")" = 7f454c46 ] || die "the extracted file is not abl.elf"
n=$(wc -c < "$T/abl.elf" | tr -d ' ')
got=$(sha256sum "$T/abl.elf" | cut -d' ' -f1)
if [ "$n" != "$ABL_SIZE" ] || [ "$got" != "$ABL_SHA" ]; then
  die "that is not the abl.elf this makes.
It must be Samsung's own S5AYG2 for SM-S931B, One UI 7 (July 2025): $ABL_SIZE bytes, sha256 $ABL_SHA.
Got $n bytes, sha256 $got."
fi

# Outer volume at 0x1000, length 0x259000 (601 blocks of 4096 bytes).
dd if="$T/abl.elf" of="$T/vol" bs=4096 skip=1 count=601 2>/dev/null
got=$(sha256sum "$T/vol" | cut -d' ' -f1)
[ "$got" = "$VOL_SHA" ] || die "the volume at 0x1000 is not S5AYG2's: sha256 $got"

head -c "$OUT_SIZE" "$T/vol" > "$T/out" || die "could not cut the volume"

# The 22 packaging bytes changed by the original make-file.py.
put() {
  printf "$2" | dd of="$T/out" bs=1 seek="$1" conv=notrunc 2>/dev/null
}
put 33 '\264'
put 34 '\013'
put 50 '\353'
put 51 '\072'
put 56 '\332'
put 57 '\005'
put 72 '\122'
put 73 '\072'
put 74 '\034'
put 75 '\135'
put 76 '\013'
put 77 '\176'
put 78 '\016'
put 80 '\232'
put 81 '\101'
put 82 '\057'
put 83 '\153'
put 84 '\215'
put 85 '\223'
put 86 '\304'
put 87 '\027'
put 88 '\100'

n=$(wc -c < "$T/out" | tr -d ' ')
got=$(sha256sum "$T/out" | cut -d' ' -f1)
if [ "$n" != "$OUT_SIZE" ] || [ "$got" != "$OUT_SHA" ]; then
  die "the result is not the expected S931B file.
It must be $OUT_SIZE bytes, sha256 $OUT_SHA.
Got $n bytes, sha256 $got.  Nothing was written."
fi

# Confirm the programs after the 0x60-byte header are untouched.
dd if="$T/out" of="$T/out.tail" bs=1 skip=96 2>/dev/null
dd if="$T/vol" of="$T/vol.tail" bs=1 skip=96 count=$((OUT_SIZE - 96)) 2>/dev/null
if cmp -s "$T/out.tail" "$T/vol.tail"; then
  packed="Samsung's, byte for byte"
else
  packed="CHANGED, which is not what ran"
fi

mv "$T/out" "./$OUT_NAME"
printf '%s: %s bytes\n' "$OUT_NAME" "$OUT_SIZE"
printf '  sha256 %s\n' "$OUT_SHA"
printf "  bytes that differ from Samsung's volume: 22, at 0x21 0x22 0x32 0x33 0x38 0x39 0x48 0x49 0x4a 0x4b 0x4c 0x4d 0x4e 0x4f 0x50 0x51 0x52 0x53 0x54 0x55 0x56 0x57 0x58\n"
printf '  the packed part that holds the programs: %s\n' "$packed"
printf '  copy it to the phone, then run phone.sh look\n'
