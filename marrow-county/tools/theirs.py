#!/usr/bin/env python3
"""Reads back a version of the place that somebody else made, so that it can be merged in here instead of being published over.

  theirs.py VERSION OUTDIR   OUTDIR/theirs.rbxm (everything in it but the terrain) and OUTDIR/src/... (its scripts, as files)

Then compare with the last version from here (git diff --no-index, git merge-file), merge, and: rbx.py known VERSION
"""
import json, os, subprocess, sys

import rbx

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "theirs")


def main():
    v, to = int(sys.argv[1]), sys.argv[2]
    os.makedirs(to, exist_ok=True)
    with open(os.path.join(HERE, "pull.luau")) as f:
        state, results, logs, out, err = rbx.run(f.read(), 200, version=v, want_binary=True)
    if not out:
        sys.exit(f"nothing came back: {state} {err}")
    print(json.dumps(results))
    path = os.path.join(to, "theirs.rbxm")
    with open(path, "wb") as f:
        f.write(out)
    subprocess.run([os.environ.get("LUNE", "lune"), "run", os.path.join(HERE, "unpack.luau"), path, os.path.join(to, "src")], check=True)


if __name__ == "__main__":
    main()
