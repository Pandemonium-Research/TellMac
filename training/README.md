# Training a small model on TellMac's commands (D-012)

Fine-tunes Google's FunctionGemma (270M parameters, built for turning sentences into function calls) so it turns a spoken request into TellMac commands. It's used when TellMac's fast phrase matcher doesn't recognise the sentence. Versions 1 and 2 were trained on this Mac with Apple's MLX. Version 3 is trained on a free Colab GPU, and some of its sentences are written by open models on FreeInference (only TellMac's command list is sent); TellMac itself still runs the model on the Mac.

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

## Version 3 (D-021 part C, training)
- **Sources** (F-031). They're fetched into `~/Library/Caches/TellMac/datasets/` and never into the repo:
  - **AndroidControl** (Google, Apache 2.0): `training/sources/android_control.py`, run on a free Colab CPU machine. It streams the 20 gzip-compressed TFRecord files (49.9 GB, mostly screenshots) and keeps only the text: 15,283 episodes, 11.7 MB, in about 9 minutes.
  - **OmniACT** (MIT) and **OVOS intents** (Apache 2.0): `training/sources/small_sets.py`. OmniACT's 9,802 task texts are read out of its zip with range requests. OVOS's test file is kept for testing only.
  - **MASSIVE** and **google/mobile-actions**, as for version 2.
- **Labels** (`training/v3/label_sources.py`, about 25 minutes on one core with the release build):
  - TellMac's own matcher, with a fixed list of common Mac apps (`training/apps.txt`, `tellmac match-file <file> training/apps.txt`), so labels never depend on the apps of the Mac that builds the data;
  - the sources' own action types (click, type, scroll, open app), and simple rules;
  - checks: every value read from a sentence (click label, typed text, search words, field) must be in that sentence; click labels lose their purpose ("July calendar ~~to view the events~~"); labels with positions, text that swallowed a place ("… in the current document"), and app names not in the sentence are dropped; MASSIVE gives only volume, media, apps, searches and settings, never clicks;
  - results are paired with sentences by the sentence `match-file` echoes, never by position (it skips empty lines; one empty MASSIVE request once shifted every later label);
  - yield: AndroidControl 20,612 of 33,692 step sentences, OmniACT 382, MASSIVE 331 (plus 11,980 "nothing fits"), mobile-actions 742 (plus 3,510). Real wording covers 37 commands, mostly clicks, typing, searches and scrolling.
- **Paraphrases** (`training/v3/paraphrase.py`): 2,566 spoken ways to say all 173 commands, with placeholders for values, from open models on FreeInference (two thirds DeepSeek V4 Flash, one third Qwen 4), one request at a time, about 175 requests. The prompts hold only TellMac's command list. The key goes to curl in a private file, never on a command line, and is deleted even if the script fails.
- **Near misses** (`training/v3/near_misses.py`): 1,526 Mac-like requests TellMac has no command for, in 9 categories (questions about the Mac, media, people, smart home, actions inside apps, file searches, pointer gestures, general knowledge, chatter), from the same models, given TellMac's full command list. Added after the first balanced model (F-032): it was better than version 2 at commands but worse at saying "nothing fits" to requests like "how much storage do I have" (→ battery) or "close the garage" (→ quit app), because near misses were 0.3% of its data against version 2's 4%. Questions TellMac's info commands answer (battery, network) are left out.
  - **Round 3** (F-033): 1,034 more in six sharper categories (room lights, opinions about music, files by date or content, "is X on?" questions, news, accessibility features), after the retrained balanced model took such requests for commands.
  - **Dropped by their words:** near misses that start with a TellMac action ("undo that last edit"), name a volume or playback control ("skip this song, I hate it") or mention settings ("show me the keyboard settings"): 80, of which 47 were in the first two rounds' data as "nothing fits". The matcher guard misses them because of their extra words.
- **The sets** (`training/v3/build_data_v3.py [set …]`, about 12 minutes a set): real sentences first, then paraphrases, then catalog and template patterns; spoken style on a third (fillers, wake words, a mishearing); multi-step requests of 2–4 steps (commas, "then", "after that", "it", "X after doing Y"); "no wait" restarts; "nothing fits", near misses first (once in the balanced sets, in two spoken forms in the large one): a quarter in balanced and large, 40% in balanced3 and balanced4, close to version 2's 44% (F-033); balanced4 also drops "nothing fits" lines that are plain screen-brightness or sound commands on a Mac ("decrease brightness", "Can you make it louder?"), which MASSIVE files as smart-light or speaker requests (17, F-034). A generated sentence TellMac's matcher reads as another command is dropped (873), and so is a "nothing fits" sentence it reads as a command, every call goes through `tellmac validate`, and nothing close to a test sentence (all of `tests/planner/`, including `compound2.tsv` and `nearmiss.tsv`, and OVOS's test file) is kept.

  | | Balanced | Large | Balanced3 | Balanced4 |
  |---|---|---|---|---|
  | Examples | 35,304 | 55,569 | 44,076 | 43,941 |
  | Single commands | 22,158 (up to 150 each) | 30,877 (up to 500 each) | 22,241 (up to 150 each) | 22,111 (up to 150 each) |
  | Multi-step | 4,000 | 10,000 | 4,000 | 4,000 |
  | Restarts | 320 | 800 | 320 | 320 |
  | "Nothing fits" | 8,826, of which 1,457 near misses | 13,892, of which 2,656 near misses | 17,515, of which 2,332 near misses | 17,510, of which 2,328 near misses |

  The balanced and large sets are as built on 15 Dec 2026, before round 3's near misses and word filter. 166 commands in each (all but run-shortcut, whose values are the user's own Shortcuts). The large set is smaller than the planned 70–80k: commands like "redo" have fewer than 100 genuinely different ways to say them, and copies would teach nothing.
- **Training on Colab** (`training/v3/train_colab.py`, driven from the Mac by `training/v3/colab_train.sh start|status|wait|fetch <set>`): the same code and settings for every set. `wait` checks once a minute and stops if the Colab session has disappeared, which happened once mid-run (F-033). LoRA rank 8, scale 20, on every linear layer; learning rate 2e-4, constant; batch 32; 2 epochs; 32-bit on a T4. Only the answer is learned. Each chat is rendered with FunctionGemma's template straight from the JSON and tokenized by the script: Hugging Face's JSON loader gives every example's arguments the same columns and fills the missing ones with None, which the first trial run learned (`{app:whatsapp,app1:None,…}`). Needs `HF_TOKEN` in `.env`: a Read token from huggingface.co/settings/tokens, after accepting the Gemma terms at huggingface.co/google/functiongemma-270m-it. The token reaches Colab inside the code sent on stdin.
- **Using a trained model:** `fetch` downloads the merged model to `~/Library/Caches/TellMac/models/tellmac-functiongemma-v3-<set>-bf16`; `mlx_lm.convert … -q --q-bits 8` makes TellMac's copy, and `TELLMAC_MODEL=<folder> tellmac model-test <file>` scores it without changing what TellMac loads. TellMac loads `tellmac-functiongemma-v3-balanced3-8bit` (`CommandModel.defaultFolder`), or version 2 when that isn't there.
- **Testing on OVOS's test file** (`training/ovos_test.py`, T-033): 1,385 voice-assistant requests never trained on, written to `~/Library/Caches/TellMac/datasets/ovos-test.tsv` and scored with `tellmac model-test` like the other sets.
- **Results so far:** F-032 (first balanced model) and F-033 (retrained balanced and large). The retrained balanced model beats version 2 on TellMac's own test sets (350 of 394 against 343) but not on MASSIVE (2,496 of 2,655 against 2,570); the large one is worse. Balanced3 (F-034) beats version 2 overall (356 of 394, MASSIVE 2,622) and turns down far more requests it can't do, but gives no plan for some plain commands, brightness most of all. Balanced4 (F-034) handles brightness too, and is TellMac's model since 16 Dec 2026: 351 of 394, MASSIVE 2,598, blind near misses 49 of 53. Two trainings on nearly the same data differ by about 20 test sentences, so a next round would train two or three copies with different random seeds and average them. Since 17 Dec 2026 TellMac uses balanced3 again: with the everyday wordings in the fast matcher it leads on MASSIVE and OVOS and makes the fewest wrong plans (F-035).

## Not learned by version 2
- **Commands added after version 2:** typing (D-016) and clicking (D-018). Only the fast matcher handles them; version 3 learns them.
- **`templates/5-nothing-fits.tsv`** has changed since: "type hello world" went when typing came, and on 15 Dec 2026 the scrolling and clicking lines TellMac can now do, and two questions network-info answers ("is wifi on right now", "what wifi network am i on").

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
