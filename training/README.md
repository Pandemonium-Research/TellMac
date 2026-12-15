# Training a small model on TellMac's commands (D-012)

Fine-tunes Google's FunctionGemma (270M parameters, built for turning sentences into function calls) so it turns a spoken request into TellMac commands. It's used when TellMac's fast phrase matcher doesn't recognise the sentence. Everything runs on this Mac with Apple's MLX; nothing leaves the machine.

## What's here

| File | What it does |
|---|---|
| `templates/*.tsv` | About 1,100 hand-written sentence patterns, 22–45 per command once filled, for all 152 usable commands. `{slot}`s are filled from value lists in `build_data.py`. |
| `build_data.py` | Builds the training data (standard library only). |
| `train.sh` | Trains a LoRA adapter with `mlx_lm.lora`. |
| `eval.py` | Scores the trained model on the frozen test sentences in `tests/planner/`, the same way `tellmac plan-test` scores Apple's model. |

## How the data is made

Following published practice (ToolACE, arXiv 2409.00920; "Linguistic and Argument Diversity…", arXiv 2601.17829; FINDINGS F-014):
- **The command first, then varied sentences:**
  - each pattern is filled with varied values (apps, sites, search words, numbers as digits or words);
  - polite words, speech filler and recognizer-style casing are added;
  - two-step requests are joined with "and"/"then".
- **"No command" examples** come from real people's requests that TellMac can't serve: weather, alarms, email and so on from Amazon's [MASSIVE](https://github.com/alexa/massive), and phone actions from Google's [mobile-actions](https://huggingface.co/datasets/google/mobile-actions), both CC BY 4.0. Any that TellMac's own matcher recognises ("go back", "pause") are dropped.
- **Real wording for volume and mute** comes from MASSIVE as well.
- **Checks:** every example goes through TellMac's validator (`tellmac validate`), and anything close to a test sentence is removed.
- **No function list in the prompt:** the model learns the commands themselves. Prompts stay tiny and nothing can be "missing from the list" (in T-010 the list of related commands lacked the right one for 15% of held-out steps).

The last build had 6,790 examples:
- 3,798 TellMac sentences;
- 887 two-step requests;
- 327 real volume and mute requests;
- 1,778 "no command" requests.

90% are used for training and 10% for checking progress.

## Version 2 (D-015)

- **Built by the same script,** with these changes:
  - a pattern file of things TellMac can't do (`templates/5-nothing-fits.tsv`);
  - 3,000 MASSIVE requests instead of 1,400, from its train and dev parts only;
  - the app nicknames;
  - anything close to the public set also removed.
- **8,772 examples:**
  - 3,771 TellMac sentences;
  - 891 two-step requests;
  - 270 real volume and mute requests;
  - 3,840 "nothing fits" requests.
- **Training:** `ADAPTERS=adapters-v2 training/train.sh`; merged into `~/Library/Caches/TellMac/models/tellmac-functiongemma-v2-8bit`.
- **A fresh test:** `massive_test.py` writes MASSIVE's held-back test part as a "nothing fits" test.
- **Results:** in FINDINGS.md F-019.

## Version 3 (D-021 part C, in progress)
- **Sources** (F-031). They're fetched into `~/Library/Caches/TellMac/datasets/` and never into the repo:
  - **AndroidControl** (Google, Apache 2.0): `training/sources/android_control.py`, run on a free Colab CPU machine. It streams the 20 gzip-compressed TFRecord files (49.9 GB, mostly screenshots) and keeps only the text: 15,283 episodes, 11.7 MB, in about 9 minutes.
  - **OmniACT** (MIT) and **OVOS intents** (Apache 2.0): `training/sources/small_sets.py`. OmniACT's 9,802 task texts are read out of its zip with range requests. OVOS's test file is kept for testing only.
  - **MASSIVE** and **google/mobile-actions**, as for version 2.
- **Labels:**
  - TellMac's own matcher, with a fixed list of common Mac apps (`training/apps.txt`, `tellmac match-file <file> training/apps.txt`), so labels never depend on the apps of the Mac that builds the data;
  - the sources' own action types (click, type, scroll, open app);
  - simple rules.
- **Plan:** two training sets from one pool (balanced ~30k, large ~70–80k), both trained on Colab with the same settings and compared on the held-back test sets.

## Not learned yet (for the next training)
- **Commands added after version 2:** typing (D-016) and clicking (D-018). These are handled by the fast matcher, so the model never plans them yet.
- **`templates/5-nothing-fits.tsv`** no longer has "type hello world", which is now a command.

## Repeat

```sh
swift build                                             # the tellmac tools build_data.py and eval.py call
python3 training/build_data.py                          # → ~/Library/Caches/TellMac/training/data
training/train.sh                                       # → ~/Library/Caches/TellMac/training/adapters
~/Library/Caches/TellMac/venv/bin/python training/eval.py
```

**Setup** (done once, approved 12 Dec 2026; about 1.8 GB in `~/Library/Caches/TellMac`):
- `python3 -m venv ~/Library/Caches/TellMac/venv && ~/Library/Caches/TellMac/venv/bin/pip install "mlx-lm[train]"` (723 MB);
- `hf download mlx-community/functiongemma-270m-it-bf16 --local-dir ~/Library/Caches/TellMac/models/functiongemma-270m-it-bf16` (543 MB, Gemma licence);
- MASSIVE 1.1, English part only (`1.1/data/en-US.jsonl`, 3.7 MB), and mobile-actions (`dataset.jsonl`, 25 MB), in `~/Library/Caches/TellMac/datasets`.

## Result (12 Dec 2026)

On the 32 frozen held-out sentences, through TellMac's pipeline: 25 right, 5 wrong actions, 2 with no plan, about 140 ms each. Apple's on-device model got 22, with 7 wrong actions, at about 1.3 s each.

Training took about 10 minutes on this Mac, and the adapter is 7.3 MB. Details: FINDINGS.md F-015, [results](../tests/planner/results/2026-12-12-functiongemma.txt).

## Using it in TellMac

Merge the trained add-on into the model and make the 8-bit copy TellMac loads (D-013):

```sh
C=~/Library/Caches/TellMac; V=$C/venv/bin
$V/mlx_lm.fuse --model $C/models/functiongemma-270m-it-bf16 --adapter-path $C/training/adapters --save-path $C/models/tellmac-functiongemma-bf16
$V/mlx_lm.convert --hf-path $C/models/tellmac-functiongemma-bf16 --mlx-path $C/models/tellmac-functiongemma-8bit -q --q-bits 8
```

`TELLMAC_MODEL=<folder> …/python training/eval.py heldout.tsv public.tsv` scores a merged folder. On 12 Dec 2026:
- 8-bit: held-out 25 of 32, public 136 of 182, 70 ms;
- full precision: 25 and 139, 95 ms.

## Licences

- **FunctionGemma:** Gemma terms of use.
- **MASSIVE:** CC BY 4.0, © Amazon.com, Inc. or its affiliates.
- **mobile-actions:** CC BY 4.0, © Google.
- **AndroidControl:** Apache 2.0, © Google (version 3).
- **OmniACT:** MIT, © Writer, Inc. (version 3).
- **OVOS intents-for-eval:** Apache 2.0, © OpenVoiceOS (version 3, testing only).

The datasets and models are not in this repo.
