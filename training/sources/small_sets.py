"""The small sources for model version 3 (D-021 part C, F-031), fetched into ~/Library/Caches/TellMac/datasets/:
- OmniACT (MIT): only the 9,802 task text files, read out of its 259 MB data.zip with HTTP range requests;
- OVOS intents-for-eval (Apache 2.0): the English files. Its test file is kept for testing, not training.
MASSIVE and google/mobile-actions were fetched for version 2 (training/README.md).

Run with macOS's certificates: SSL_CERT_FILE=/etc/ssl/cert.pem python3 training/sources/small_sets.py
"""
import collections
import io
import json
import os
import urllib.request
import zipfile

CACHE = os.path.expanduser("~/Library/Caches/TellMac/datasets")
OMNIACT_ZIP = "https://huggingface.co/datasets/Writer/omniact/resolve/main/data.zip"
OVOS = "https://huggingface.co/datasets/OpenVoiceOS/intents-for-eval/resolve/main/en-US/{}.jsonl"
BLOCK = 1 << 20


class RemoteFile(io.RawIOBase):
    """A file on a web server, read with HTTP range requests (so a zip's index and a few members can be read)."""

    def __init__(self, url):
        with urllib.request.urlopen(urllib.request.Request(url, method="HEAD")) as r:
            self.size = int(r.headers["Content-Length"])
            self.url = r.geturl()
        self.pos = 0
        self.cache = collections.OrderedDict()

    def seekable(self):
        return True

    def readable(self):
        return True

    def tell(self):
        return self.pos

    def seek(self, offset, whence=0):
        self.pos = offset if whence == 0 else (self.pos + offset if whence == 1 else self.size + offset)
        return self.pos

    def block(self, i):
        if i not in self.cache:
            start, end = i * BLOCK, min(self.size, (i + 1) * BLOCK) - 1
            with urllib.request.urlopen(urllib.request.Request(self.url, headers={"Range": f"bytes={start}-{end}"})) as r:
                self.cache[i] = r.read()
            if len(self.cache) > 64:
                self.cache.popitem(last=False)
        return self.cache[i]

    def read(self, n=-1):
        if n < 0:
            n = self.size - self.pos
        out = bytearray()
        while n > 0 and self.pos < self.size:
            i = self.pos // BLOCK
            chunk = self.block(i)[self.pos - i * BLOCK:][:n]
            out += chunk
            self.pos += len(chunk)
            n -= len(chunk)
        return bytes(out)

    def readinto(self, b):
        data = self.read(len(b))
        b[:len(data)] = data
        return len(data)


def main():
    os.makedirs(os.path.join(CACHE, "omniact"), exist_ok=True)
    z = zipfile.ZipFile(RemoteFile(OMNIACT_ZIP))
    tasks = {n: z.read(n).decode("utf-8", "replace") for n in z.namelist() if n.startswith("data/tasks/") and n.endswith(".txt")}
    json.dump(tasks, open(os.path.join(CACHE, "omniact", "tasks.json"), "w"))
    print("OmniACT task files:", len(tasks))
    os.makedirs(os.path.join(CACHE, "ovos"), exist_ok=True)
    for name in ("test", "train_templates", "train_keywords"):
        with urllib.request.urlopen(OVOS.format(name)) as r:
            data = r.read()
        open(os.path.join(CACHE, "ovos", name + ".jsonl"), "wb").write(data)
        print(f"OVOS {name}: {data.count(b'\n')} rows")


if __name__ == "__main__":
    main()
