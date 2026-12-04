#!/usr/bin/env bash
# Downloads every part of the kit listed in kit/manifest.tsv and records or verifies its SHA-256.
# Rerunnable: a file that exists and matches its recorded checksum is skipped.
cd "$(dirname "$0")/.." || exit 1
PAI_HF_REPO=${PAI_HF_REPO-msarmadsohail/personal-ai-kit-models}   # your own copy, tried first; set it to empty to skip
SUMS=kit/checksums.sha256; touch $SUMS
grep -v '^#' kit/manifest.tsv | while IFS=$'\t' read -r kind target url want; do
  [ -z "$target" ] && continue
  mkdir -p "$(dirname "$target")"
  have=$(grep " $target\$" $SUMS | cut -d' ' -f1); [ -z "$have" ] && have=$want
  if [ -f "$target" ] && [ -n "$have" ] && [ "$(sha256sum "$target" | cut -d' ' -f1)" = "$have" ]; then echo "OK (cached)  $target"; continue; fi
  echo "GET  $target"
  # Try the owner's own Hugging Face copy first (set PAI_HF_REPO), then the original source.
  ok=""
  if [ -n "$PAI_HF_REPO" ]; then curl -sSL --fail -C - ${HF_TOKEN:+-H "Authorization: Bearer $HF_TOKEN"} -o "$target" "https://huggingface.co/$PAI_HF_REPO/resolve/main/$target" && ok=1; fi
  [ -z "$ok" ] && { curl -sSL --fail -C - -o "$target" "$url" || { echo "FAILED $target"; continue; }; }
  got=$(sha256sum "$target" | cut -d' ' -f1)
  # The manifest checksum is the authority. A partial download fails here and is resumed on the next run.
  if [ -n "$want" ] && [ "$got" != "$want" ]; then echo "CHECKSUM MISMATCH $target (incomplete or corrupt; run again to resume)"; continue; fi
  if [ -n "$have" ] && [ "$got" != "$have" ]; then echo "CHECKSUM MISMATCH $target"; continue; fi
  [ -z "$have" ] && echo "$got  $target" >> $SUMS
  echo "OK   $target  $got  $(du -h "$target" | cut -f1)"
done
if [ ! -f runner/llama-server.exe ]; then z=$(ls runner/*.zip 2>/dev/null | head -1); [ -n "$z" ] && unzip -q -o "$z" -d runner && echo "unpacked runner"; fi
if [ -z "$(find speech -name 'whisper-cli.exe' 2>/dev/null | head -1)" ]; then z=$(ls speech/whisper-*.zip 2>/dev/null | head -1); [ -n "$z" ] && unzip -q -o "$z" -d speech/bin && echo "unpacked speech program"; fi
find runner -name 'llama-server.exe' | head -1; find speech -name 'whisper-cli.exe' 2>/dev/null | head -1
