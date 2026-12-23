"""Run with python3 run_startup_open_files.py /path/to/BlitzMax/bin/bmk on macOS."""

import argparse
from collections import Counter
from pathlib import Path
import plistlib
import shutil
import subprocess
import tempfile
import time
import unicodedata
import uuid


def normalized(value):
    return unicodedata.normalize("NFC", value)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("bmk", type=Path)
    parser.add_argument("--bcc2", action="store_true", help="select bcc2 explicitly in bmk")
    options = parser.parse_args()

    with tempfile.TemporaryDirectory(prefix="appstub-open-files-") as directory:
        root = Path(directory).resolve()
        for name in ("startup_open_files.bmx", "startup_open_files.m"):
            shutil.copyfile(Path(__file__).with_name(name), root / name)
        source = root / "startup_open_files.bmx"
        build_flags = ["-bcc2"] if options.bcc2 else []
        subprocess.run([options.bmk.resolve(), "makeapp", *build_flags, "-r", "-t", "gui",
                        "-o", root / "OpenFilesProbe", source], check=True)
        bundle = root / "OpenFilesProbe.app"
        plist = bundle / "Contents" / "Info.plist"
        with plist.open("rb") as stream:
            config = plistlib.load(stream)
        config["CFBundleIdentifier"] = "org.blitzmax.appstub-test." + uuid.uuid4().hex
        config["CFBundleDocumentTypes"] = [{
            "CFBundleTypeName": "Text",
            "CFBundleTypeRole": "Viewer",
            "LSItemContentTypes": ["public.plain-text"],
        }]
        with plist.open("wb") as stream:
            plistlib.dump(config, stream)

        documents = [root / f"{index:02} café 東京.txt" for index in range(13)]
        for document in documents:
            document.write_text("startup file\n", encoding="utf-8")
        open_app = ["/usr/bin/open", "-g", "-a", bundle]
        launch = [*open_app, "-n", "-W", "--stderr", root / "stderr"]
        output = root / "startup"
        flags = ["--probe", "two words café"]
        subprocess.run([*launch, "--stdout", output, *documents[:12], "--args", *flags],
                       check=True, timeout=25)
        lines = output.read_text(encoding="utf-8").splitlines()
        expected_documents = Counter(normalized("arg " + str(path)) for path in documents[:12])
        if lines[:2] != ["arg " + flag for flag in flags] or Counter(map(normalized, lines[2:])) != expected_documents:
            raise AssertionError(f"Expected both flags and all 12 startup documents, got {lines!r}")

        output = root / "running"
        with subprocess.Popen([*launch, "--stdout", output, "--args", "--wait-for-document"]) as process:
            try:
                deadline = time.monotonic() + 10
                while not output.exists() or "ready" not in output.read_text(encoding="utf-8").splitlines():
                    if process.poll() is not None or time.monotonic() >= deadline:
                        raise RuntimeError("Application did not register its open-file hook")
                    time.sleep(0.05)
                subprocess.run([*open_app, documents[-1]], check=True, timeout=10)
                if process.wait(timeout=20):
                    raise RuntimeError("Application did not finish cleanly")
            finally:
                if process.poll() is None:
                    process.kill()
        lines = output.read_text(encoding="utf-8").splitlines()
        expected = ["arg --wait-for-document", "ready", "opened " + str(documents[-1])]
        if list(map(normalized, lines)) != list(map(normalized, expected)):
            raise AssertionError(f"Expected the running app to receive one document, got {lines!r}")

    print("macOS AppStub startup and running open-file tests passed")


if __name__ == "__main__":
    main()
