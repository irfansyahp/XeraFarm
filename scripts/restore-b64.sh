#!/bin/bash
# Pulihkan aset biner dari file .b64 (ikon, logo, font, gambar test).
# PENTING: base64 macOS menolak nama file sebagai argumen
# ("base64 -d file" -> exit 64 di macos-latest); file harus masuk
# lewat stdin atau -i. Bentuk stdin + --decode jalan di macOS & Linux.
set -euo pipefail
count=0
while IFS= read -r -d '' f; do
  base64 --decode < "$f" > "${f%.b64}"
  count=$((count + 1))
done < <(find . -name '*.b64' -print0)
echo "restore-b64: $count file dipulihkan"
