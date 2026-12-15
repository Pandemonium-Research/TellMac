"""Model version 3, step 5: trains FunctionGemma 270M on one version-3 set, on a Colab GPU (D-021 part C).

Runs on the Colab machine, not the Mac (colab_train.sh uploads it with the data and starts it). The same code and
settings train both sets, so the balanced and the large model differ only in their data. The settings follow
version 2's MLX training (training/train.sh) as closely as Hugging Face's tools allow:
- LoRA rank 8, scale 20 (alpha 160), dropout 0, on every linear layer of all 18 layers;
- learning rate 2e-4, constant; batch 32; sequences up to 256 tokens; loss on the answer only (mlx's --mask-prompt).
  Version 2 used batch 8 at 1e-4: on the T4, batch 32 trains twice as many examples a second (28.5, trial of
  15 Dec 2026), so both sets fit in free Colab time; the rate goes up with the batch;
- full 32-bit precision: the T4 has no bf16, and Gemma 3 overflows in fp16;
- epochs instead of a fixed step count: version 2 saw its 7,894 examples about 1.5 times, version 3 sees each twice.
Afterwards the add-on is merged into the model and saved in bf16; the Mac turns that into TellMac's 8-bit MLX copy.

Needs HF_TOKEN in the environment: FunctionGemma is gated behind Google's Gemma terms (accepted on Hugging Face).

Usage (on Colab): python train_colab.py --data /content/v3/balanced --out /content/out/balanced
"""
import argparse
import json
import os
import time

import torch
from datasets import Dataset
from peft import LoraConfig
from transformers import AutoModelForCausalLM, AutoTokenizer, TrainerCallback
from trl import SFTConfig, SFTTrainer

BASE = "google/functiongemma-270m-it"


class Progress(TrainerCallback):
    """One line per report, flushed: colab_train.sh reads the log while training runs."""

    def __init__(self):
        self.start = time.time()

    def on_log(self, args, state, control, logs=None, **kwargs):
        if logs:
            done = state.global_step / max(1, state.max_steps)
            left = (time.time() - self.start) * (1 - done) / max(done, 1e-6)
            shown = {k: round(v, 4) if isinstance(v, float) else v for k, v in logs.items()}
            print(f"step {state.global_step}/{state.max_steps} ({done:.0%}, about {left / 60:.0f} min left) {json.dumps(shown)}", flush=True)


def tokenized(tokenizer, path):
    """Each chat rendered with FunctionGemma's template straight from the JSON, as mlx_lm did for version 2, then
    tokenized here: the trainer gets token ids and a mask that marks the answer (only the answer is learned, as
    mlx's --mask-prompt). Not through datasets' JSON loader: it gives every example's arguments the same columns
    and fills the missing ones with None, and the template then writes them out ({app:whatsapp,app1:None,...}),
    which the first trial run learned (15 Dec 2026)."""
    rows, longest = [], 0
    for line in open(path, encoding="utf-8"):
        messages = json.loads(line)["messages"]
        prompt = tokenizer.apply_chat_template(messages[:-1], tokenize=False, add_generation_prompt=True)
        full = tokenizer.apply_chat_template(messages, tokenize=False)
        assert full.startswith(prompt) and ":None" not in full, full
        p = tokenizer(prompt, add_special_tokens=False)["input_ids"]  # the template already starts with <bos>
        c = tokenizer(full[len(prompt):], add_special_tokens=False)["input_ids"]
        longest = max(longest, len(p) + len(c))
        rows.append({"input_ids": p + c, "completion_mask": [0] * len(p) + [1] * len(c)})
    print(f"{path}: {len(rows)} examples, longest {longest} tokens", flush=True)
    return Dataset.from_list(rows)


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--data", required=True)
    a.add_argument("--out", required=True)
    a.add_argument("--epochs", type=float, default=2)
    a.add_argument("--lr", type=float, default=2e-4)
    a.add_argument("--batch", type=int, default=32)
    args = a.parse_args()
    os.makedirs(args.out, exist_ok=True)

    tokenizer = AutoTokenizer.from_pretrained(BASE, token=os.environ["HF_TOKEN"])
    model = AutoModelForCausalLM.from_pretrained(BASE, token=os.environ["HF_TOKEN"], torch_dtype=torch.float32,
                                                 attn_implementation="eager")  # eager: Gemma 3's advice for training
    data = {"train": tokenized(tokenizer, os.path.join(args.data, "train.jsonl")),
            "validation": tokenized(tokenizer, os.path.join(args.data, "valid.jsonl"))}

    config = SFTConfig(
        output_dir=os.path.join(args.out, "checkpoints"),
        num_train_epochs=args.epochs, learning_rate=args.lr, lr_scheduler_type="constant", warmup_steps=0,
        per_device_train_batch_size=args.batch, per_device_eval_batch_size=16, max_length=256,
        completion_only_loss=True, packing=False,
        logging_steps=50, eval_strategy="steps", eval_steps=500, save_strategy="steps", save_steps=1000, save_total_limit=2,
        bf16=False, fp16=False, report_to="none", seed=12122026, dataloader_num_workers=2,
    )
    lora = LoraConfig(r=8, lora_alpha=160, lora_dropout=0.0, target_modules="all-linear", task_type="CAUSAL_LM")
    trainer = SFTTrainer(model=model, args=config, train_dataset=data["train"], eval_dataset=data["validation"],
                         processing_class=tokenizer, peft_config=lora, callbacks=[Progress()])
    # One example as the model will see it, to check the format before hours of training.
    for i in range(3):  # TRL folds the mask into labels (-100 = not learned) and drops completion_mask
        e = trainer.train_dataset[i]
        assert "labels" in e, "no labels: the answer mask was lost, so the prompts would be learned too"
        answer = [t for t, l in zip(e["input_ids"], e["labels"]) if l != -100]
        assert 0 < len(answer) < len(e["input_ids"]), "the mask doesn't separate the prompt from the answer"
        print(f"example {i} as trained:\n{tokenizer.decode(e['input_ids'])}\n  learned part: {tokenizer.decode(answer)!r}", flush=True)
    trainer.train()
    final = trainer.evaluate()
    print("final validation:", json.dumps(final), flush=True)

    merged = trainer.model.merge_and_unload()
    merged = merged.to(torch.bfloat16)
    folder = os.path.join(args.out, "merged")
    merged.save_pretrained(folder, safe_serialization=True)
    tokenizer.save_pretrained(folder)
    json.dump({"base": BASE, "data": args.data, "epochs": args.epochs, "lr": args.lr, "batch": args.batch,
               "lora": {"r": 8, "alpha": 160, "targets": "all-linear"}, "final": final,
               "log": trainer.state.log_history}, open(os.path.join(args.out, "training.json"), "w"), indent=1)
    print("DONE", folder, flush=True)


if __name__ == "__main__":
    main()
