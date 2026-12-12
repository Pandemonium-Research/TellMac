#!/bin/bash
# Trains a LoRA adapter for FunctionGemma 270M on TellMac's commands with Apple's MLX (D-012).
# Needs: training/build_data.py run first; the venv and model in ~/Library/Caches/TellMac (see training/README.md).
set -euo pipefail
C="$HOME/Library/Caches/TellMac"
"$C/venv/bin/mlx_lm.lora" \
  --model "$C/models/functiongemma-270m-it-bf16" \
  --train --data "$C/training/data" \
  --fine-tune-type lora --num-layers 18 \
  --batch-size 8 --iters "${ITERS:-1500}" --learning-rate "${LR:-1e-4}" \
  --mask-prompt --max-seq-length 256 \
  --steps-per-report 50 --steps-per-eval 250 --val-batches 25 --save-every 500 \
  --adapter-path "$C/training/${ADAPTERS:-adapters}" --seed 12122026
