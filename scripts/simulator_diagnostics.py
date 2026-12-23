"""Run a simulator suite with periodic progress and a bounded stall timeout."""
import os
from pathlib import Path
import subprocess
import sys
import time

device = os.environ["DEVICE"]
args = ["xcodebuild", "test-without-building", "-project", "BubbleQuest.xcodeproj",
        "-scheme", "BubbleQuest", "-destination", f"platform=iOS Simulator,id={device}",
        "-derivedDataPath", "build/DerivedData", "-parallel-testing-enabled", "NO",
        "CODE_SIGNING_ALLOWED=NO", *sys.argv[1:]]
out = Path("build/simulator-test.log")
with out.open("w") as log:
    test = subprocess.Popen(args, stdout=log, stderr=subprocess.STDOUT, env=dict(os.environ, NSUnbufferedIO="YES"))
    offset = 0
    changed = time.monotonic()
    while True:
        status = test.poll()
        data = out.read_bytes()
        if len(data) > offset:
            changed = time.monotonic()
            print(data[offset:].decode("utf8", "replace"), flush=True)
            offset = len(data)
        if status is not None:
            sys.exit(status)
        subprocess.run(["sh", "-c", "ps -axo rss,pcpu,comm | sort -rn | head -8"])
        if time.monotonic() - changed > 240:
            print("::error::No simulator test output for 4 minutes.", flush=True)
            test.terminate()
            subprocess.run(["xcrun", "simctl", "shutdown", device], timeout=60)
            sys.exit(1)
        time.sleep(10)
