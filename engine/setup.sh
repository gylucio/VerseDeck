#!/bin/bash
set -euo pipefail
umask 077
src=$(cd "$(dirname "$0")" && pwd)
cd "${VERSEDECK_RUNTIME:?Missing runtime directory}"
export PATH="$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
export HF_HUB_DISABLE_TELEMETRY=1 HF_HUB_DISABLE_IMPLICIT_TOKEN=1 GIT_TERMINAL_PROMPT=0
export PYTHONDONTWRITEBYTECODE=1
unset VIRTUAL_ENV HF_HUB_OFFLINE
[[ $(uname -m) = arm64 ]] || { echo "Apple silicon required"; exit 1; }
task=${1:-check}
if [[ $task = check ]]; then
  for tool in uv ffmpeg git; do command -v "$tool" || echo "Missing: $tool"; done
  for component in core lyrics music audio voice; do
    [[ -f ".$component-ready" ]] && echo "$component ✓" || echo "$component —"
  done
  df -h . | tail -1 | awk '{ print "Available: " $4 }'
  exit 0
fi
[[ $task =~ ^(core|lyrics|music|audio|voice)$ ]] || exit 2
for tool in uv ffmpeg; do
  if ! command -v "$tool" >/dev/null; then
    command -v brew >/dev/null || { echo "Install Homebrew or provide uv + ffmpeg. https://brew.sh"; exit 1; }
    brew install "$tool"
  fi
done
install_env() {
  local dir=$1
  [[ -x "$dir/bin/python" ]] || uv venv --python 3.11 "$dir"
  uv pip install --python "$dir/bin/python" -r "$src/${dir#.}.lock"
}
checkout() {
  local folder=$1 upstream=$2 revision=$3
  if [[ ! -d "$folder/.git" ]]; then
    git clone --no-checkout "$upstream" "$folder"
  fi
  [[ $(git -C "$folder" remote get-url origin) = "$upstream" ]] || exit 1
  git -C "$folder" checkout --detach "$revision"
  [[ $(git -C "$folder" rev-parse HEAD) = "$revision" ]]
}
echo "1/2 · Python 3.11 + FFmpeg"
install_env .venv
.venv/bin/python -c 'import numpy, scipy, PIL, pypinyin, mlx_whisper, mlx_lm'
ffmpeg -version >/dev/null
touch .core-ready
echo "2/2 · $task"
case "$task" in
lyrics)
  .venv/bin/python -c 'from mlx_lm import load; load("mlx-community/Qwen3-1.7B-4bit")'
  ;;
music)
  checkout .ace https://github.com/ServeurpersoCom/acestep.cpp dea01b490beb0a58dfd6d4b8d37bfb8392236176
  git -C .ace submodule update --init --depth 1
  bash "$src/build_ace.sh"
  .venv/bin/python "$src/fetch_models.py"
  ;;
audio|voice)
  install_env .voice
  .voice/bin/python -c 'from demucs.pretrained import get_model; get_model("htdemucs")'
  .venv/bin/python -c 'from huggingface_hub import snapshot_download; snapshot_download("mlx-community/whisper-large-v3-turbo")'
  touch .audio-ready
  if [[ $task = voice ]]; then
    checkout .seed-vc https://github.com/Plachtaa/seed-vc.git 51383efd921027683c89e5348211d93ff12ac2a8
    patch -s -o .seed-vc/metal.tmp .seed-vc/inference.py < "$src/seed.patch"
    mv .seed-vc/metal.tmp .seed-vc/openrap_metal.py
    (cd .seed-vc && ../.voice/bin/python - <<'PY'
from huggingface_hub import hf_hub_download
for model, names in {
    "Plachta/Seed-VC": ["DiT_seed_v2_uvit_whisper_base_f0_44k_bigvgan_pruned_ft_ema_v2.pth", "config_dit_mel_seed_uvit_whisper_base_f0_44k.yml"],
    "lj1995/VoiceConversionWebUI": ["rmvpe.pt"],
    "funasr/campplus": ["campplus_cn_common.bin"],
    "openai/whisper-small": ["config.json", "preprocessor_config.json", "model.safetensors"],
    "nvidia/bigvgan_v2_44khz_128band_512x": ["config.json", "bigvgan_generator.pt"],
}.items():
    print(model, flush=True)
    cache = "checkpoints/hf_cache" if model.startswith(("openai/", "nvidia/")) else "checkpoints"
    for filename in names:
        hf_hub_download(model, filename, cache_dir=cache)
PY
    )
  fi
  ;;
esac
touch ".$task-ready"
echo "✓ $task"
