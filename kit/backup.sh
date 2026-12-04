#!/usr/bin/env bash
# Back the kit up off this machine. The Hugging Face repository is public on purpose: it holds only open-source files, and restoring needs no login. Each part is skipped, with a message, if its destination is not ready.
#   bash kit/backup.sh
# Settings (environment variables, defaults shown):
#   PAI_GITHUB_KIT=git@github.com:msarmadsohail/personal-ai-kit.git    code, settings, tests, docs
#   PAI_GITHUB_MEMORY=git@github.com:msarmadsohail/pai-memory.git      memory notes (must be PRIVATE)
#   PAI_HF_REPO=msarmadsohail/personal-ai-kit-models                   large files (public; no personal data)
# Hugging Face needs a login done by the owner beforehand:  .venv-hf/Scripts/hf auth login
cd "$(dirname "$0")/.." || exit 1
KIT_REPO=${PAI_GITHUB_KIT:-git@github.com:msarmadsohail/personal-ai-kit.git}
MEM_REPO=${PAI_GITHUB_MEMORY:-git@github.com:msarmadsohail/pai-memory.git}
HF_REPO=${PAI_HF_REPO:-msarmadsohail/personal-ai-kit-models}

echo "== 1. code to GitHub"
if git ls-remote "$KIT_REPO" >/dev/null 2>&1; then git push "$KIT_REPO" --all && echo "done"; else echo "SKIPPED: $KIT_REPO does not exist yet"; fi

echo "== 2. memory to GitHub (private)"
if git ls-remote "$MEM_REPO" >/dev/null 2>&1; then
  OWNER_REPO=$(echo "$MEM_REPO" | sed -E 's#.*github.com[:/]##; s#\.git$##')
  VIS=$(curl -s -o /dev/null -w '%{http_code}' "https://api.github.com/repos/$OWNER_REPO")
  if [ "$VIS" = 200 ]; then echo "REFUSED: $OWNER_REPO is public. Memory only goes to a private repository."; else git -C memory push "$MEM_REPO" --all && echo "done"; fi
else echo "SKIPPED: $MEM_REPO does not exist yet"; fi

echo "== 3. large files to Hugging Face (private)"
HF=.venv-hf/Scripts/hf; [ -x "$HF" ] || HF=.venv-hf/bin/hf
if [ ! -x "$HF" ]; then echo "SKIPPED: run  python -m venv .venv-hf && .venv-hf/Scripts/pip install huggingface_hub  first"
elif ! "$HF" auth whoami >/dev/null 2>&1; then echo "SKIPPED: not logged in. Run  $HF auth login  yourself"
else
  "$HF" repos create "$HF_REPO" --repo-type model --exist-ok >/dev/null 2>&1 || true
  PRIV=$("$HF" repo info "$HF_REPO" 2>/dev/null | grep -io '"private": *true' || true)
  for d in models runner speech kit/offline; do
    [ -d "$d" ] && "$HF" upload "$HF_REPO" "$d" "$d" --repo-type model --commit-message "backup $d" && echo "uploaded $d"
  done
  "$HF" upload "$HF_REPO" kit/checksums.sha256 kit/checksums.sha256 --repo-type model >/dev/null && echo "uploaded checksums"
fi
