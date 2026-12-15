"""AndroidControl (Google, Apache 2.0): the text of every episode, without the screenshots (D-021 part C, F-031).

Runs on a Colab VM (`colab exec`): each of the 20 gzip-compressed TFRecord files (~2.5 GB, mostly screenshots) is
read as a stream straight from Google's storage, decompressed and parsed as it arrives, so nothing is written to disk but the text.
Run: `colab new -s data`, then `colab exec -s data -f training/sources/android_control.py`, then
`colab download -s data /content/android_control_text.jsonl ~/Library/Caches/TellMac/datasets/android_control/`, then
`colab stop -s data`. About 9 minutes on a free CPU machine; 15,283 episodes, 11.7 MB.
Output: /content/android_control_text.jsonl, one episode per line:
  {"episode_id": 123, "goal": "...", "steps": [{"instruction": "...", "action": {...}}, ...]}
No TensorFlow needed: TFRecords and tf.train.Example are read with a small protobuf reader.
"""
import gzip
import json
import struct
import sys
import time
import urllib.request

BASE = "https://storage.googleapis.com/gresearch/android_control/"
SHARDS = [f"android_control-{i:05d}-of-00020" for i in range(20)]
OUT = "/content/android_control_text.jsonl"


def varint(b, i):
    shift = result = 0
    while True:
        c = b[i]
        i += 1
        result |= (c & 0x7F) << shift
        shift += 7
        if not c & 0x80:
            return result, i


def fields(b):
    """(field number, value) pairs of a protobuf message; length-delimited values as bytes."""
    i, n = 0, len(b)
    while i < n:
        key, i = varint(b, i)
        num, wire = key >> 3, key & 7
        if wire == 2:
            length, i = varint(b, i)
            yield num, b[i:i + length]
            i += length
        elif wire == 0:
            v, i = varint(b, i)
            yield num, v
        elif wire == 5:
            yield num, b[i:i + 4]
            i += 4
        elif wire == 1:
            yield num, b[i:i + 8]
            i += 8
        else:
            raise ValueError(f"wire type {wire}")


WANTED_BYTES = ("goal", "step_instructions", "actions")


def parse_example(record):
    """The text features of one tf.train.Example: goal, step instructions, actions (JSON) and the episode id."""
    out = {}
    for num, features in fields(record):
        if num != 1:  # Example.features
            continue
        for _, entry in fields(features):  # map<string, Feature> entries
            key, feature = None, None
            for f, v in fields(entry):
                if f == 1:
                    key = v.decode()
                elif f == 2:
                    feature = v
            if key in WANTED_BYTES:
                for kind, lst in fields(feature):
                    if kind == 1:  # BytesList
                        out[key] = [v.decode("utf-8", "replace") for f5, v in fields(lst) if f5 == 1]
            elif key == "episode_id":
                for kind, lst in fields(feature):
                    if kind == 3:  # Int64List (packed or not)
                        for f5, v in fields(lst):
                            if f5 == 1:
                                out["episode_id"] = v if isinstance(v, int) else varint(v, 0)[0]
    return out


def read_exact(stream, n):
    buf = bytearray()
    while len(buf) < n:
        chunk = stream.read(n - len(buf))
        if not chunk:
            return None
        buf += chunk
    return bytes(buf)


def records(stream):
    """TFRecord framing: 8-byte length, 4-byte length CRC, data, 4-byte data CRC."""
    while True:
        head = read_exact(stream, 12)
        if head is None:
            return
        (length,) = struct.unpack("<Q", head[:8])
        data = read_exact(stream, length)
        if data is None or read_exact(stream, 4) is None:
            return
        yield data


def main():
    shards = SHARDS if len(sys.argv) < 2 else [SHARDS[int(a)] for a in sys.argv[1:]]
    total = 0
    started = time.time()
    with open(OUT, "a", encoding="utf-8") as out:
        for name in shards:
            t = time.time()
            n = 0
            with urllib.request.urlopen(BASE + name, timeout=120) as response:
                # The files are gzip-compressed TFRecords (AndroidControl's README reads them with compression_type="GZIP").
                stream = gzip.GzipFile(fileobj=response)
                for rec in records(stream):
                    e = parse_example(rec)
                    steps = [{"instruction": s, "action": json.loads(a)} for s, a in zip(e.get("step_instructions", []), e.get("actions", []))]
                    out.write(json.dumps({"episode_id": e.get("episode_id"), "goal": (e.get("goal") or [""])[0], "steps": steps},
                                         ensure_ascii=False) + "\n")
                    n += 1
                    # `colab exec` gives up after 30 s with no output (T-027): say something every 200 episodes.
                    if n % 200 == 0:
                        print(f"  {name}: {n} episodes", flush=True)
            out.flush()
            total += n
            print(f"{name}: {n} episodes in {time.time() - t:.0f} s (total {total}, {time.time() - started:.0f} s)", flush=True)
    print("done:", total, "episodes →", OUT)


if __name__ == "__main__":
    main()
