#!/bin/bash
# Model version 3, step 5: trains one version-3 set on a Colab T4 with train_colab.py (D-021 part C).
#   training/v3/colab_train.sh start balanced    new session, upload code and data, start training (returns at once)
#   training/v3/colab_train.sh status balanced   the last lines of the training log
#   training/v3/colab_train.sh wait balanced     check once a minute until training ends; fails if the session is gone
#   training/v3/colab_train.sh fetch balanced    download the merged model and its log, then stop the session
# Every set uses the same code and settings. Needs the Colab CLI (signed in) and HF_TOKEN in TellMac's .env.
# The token goes to Colab inside the code sent on stdin: never on a command line, where the process list shows it.
set -euo pipefail
ACTION=${1:?start, status, wait or fetch}; SET=${2:?a set built by build_data_v3.py, one of its SETS: balanced, large, balanced3 or balanced4}
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
C="$HOME/Library/Caches/TellMac"; DATA="$C/training/v3/$SET"; S="tellmac-$SET"
COLAB="${COLAB:-$HOME/.local/bin/colab}"

case "$ACTION" in
start)
  [ -f "$DATA/train.jsonl" ] || { echo "No $DATA/train.jsonl: run build_data_v3.py first"; exit 1; }
  grep -q '^HF_TOKEN=hf_' "$ROOT/.env" || { echo "HF_TOKEN is not in .env (see training/README.md)"; exit 1; }
  "$COLAB" new -s "$S" --gpu T4
  "$COLAB" exec -s "$S" <<< 'import os; os.makedirs(f"/content/v3/'"$SET"'", exist_ok=True); os.makedirs("/content/out", exist_ok=True); print("folders ready")'
  "$COLAB" upload -s "$S" "$ROOT/training/v3/train_colab.py" /content/train_colab.py
  "$COLAB" upload -s "$S" "$DATA/train.jsonl" "/content/v3/$SET/train.jsonl"
  "$COLAB" upload -s "$S" "$DATA/valid.jsonl" "/content/v3/$SET/valid.jsonl"
  "$COLAB" install -s "$S" trl peft datasets
  python3 -I - "$ROOT/.env" "$SET" "${TRAIN_ARGS:-}" <<'EOF' | "$COLAB" exec -s "$S"
import json, sys
token = next(l.split("=", 1)[1].strip() for l in open(sys.argv[1]) if l.startswith("HF_TOKEN="))
s = sys.argv[2]
extra = sys.argv[3].split()  # TRAIN_ARGS="--batch 32" for a trial; the real runs use train_colab.py's defaults
print(f"""import os, subprocess, sys
os.environ["HF_TOKEN"] = {json.dumps(token)}
log = open("/content/train-{s}.log", "w")
p = subprocess.Popen([sys.executable, "-u", "/content/train_colab.py", "--data", "/content/v3/{s}", "--out", "/content/out/{s}"] + {json.dumps(extra)},
                     stdout=log, stderr=subprocess.STDOUT, env=os.environ)
print("training started, process", p.pid)""")
EOF
  echo "Started. Check with: $0 status $SET"
  ;;
status)
  "$COLAB" exec -s "$S" --timeout 120 <<< 'import subprocess; print(subprocess.run("nvidia-smi --query-gpu=utilization.gpu,memory.used --format=csv,noheader", shell=True, capture_output=True, text=True).stdout.strip()); t = open("/content/train-'"$SET"'.log").read(); print(t[-2500:])'
  ;;
wait)
  # Checks once a minute until training ends. A Colab session can disappear mid-run (F-033): three checks without an
  # answer mean it's gone, so this stops instead of waiting for a log that will never finish.
  missing=0
  while true; do
    line=$("$COLAB" exec -s "$S" --timeout 120 <<< 'import re; t = open("/content/train-'"$SET"'.log").read(); s = re.findall(r"step \d+/\d+ \([^)]*\)", t); print("STATE", "DONE" if "DONE" in t else ("ERROR" if "Traceback" in t else "RUNNING"), s[-1] if s else "")' 2>&1 | grep STATE || true)
    echo "$(date +%H:%M) ${line:-no answer from the session}"
    if [ -z "$line" ]; then
      missing=$((missing + 1))
      [ "$missing" -ge 3 ] && { echo "The Colab session is gone: start the training again."; exit 1; }
    else
      missing=0
    fi
    case "$line" in *DONE*) exit 0 ;; *ERROR*) echo "Training failed: see $0 status $SET"; exit 1 ;; esac
    sleep 60
  done
  ;;
fetch)
  "$COLAB" exec -s "$S" --timeout 900 <<< 'import shutil; shutil.copy("/content/train-'"$SET"'.log", "/content/out/'"$SET"'/merged/train.log"); shutil.copy("/content/out/'"$SET"'/training.json", "/content/out/'"$SET"'/merged/training.json"); print(shutil.make_archive("/content/'"$SET"'-merged", "tar", "/content/out/'"$SET"'/merged"))'
  mkdir -p "$C/models"
  "$COLAB" download -s "$S" "/content/$SET-merged.tar" "$C/models/tellmac-functiongemma-v3-$SET-bf16.tar"
  rm -rf "$C/models/tellmac-functiongemma-v3-$SET-bf16"; mkdir -p "$C/models/tellmac-functiongemma-v3-$SET-bf16"
  tar -xf "$C/models/tellmac-functiongemma-v3-$SET-bf16.tar" -C "$C/models/tellmac-functiongemma-v3-$SET-bf16"
  rm "$C/models/tellmac-functiongemma-v3-$SET-bf16.tar"
  "$COLAB" stop -s "$S"
  echo "Downloaded to $C/models/tellmac-functiongemma-v3-$SET-bf16; the Colab session is stopped."
  ;;
*) echo "start, status, wait or fetch"; exit 1 ;;
esac
