"""On Windows, run python check_console.py PATH_TO_COMPILED_console_output.exe."""
import ctypes as c
import msvcrt
from pathlib import Path
import subprocess
import sys
import tempfile
import traceback


def check_bytes(data, expected):
    # Leave existing CRT newline translation to the runtime.
    assert data.decode("utf-8").replace("\r", "") == expected, data


STDOUT = "Привет мир\nМосква\nЧай"
STDERR = "Ошибка\nКиев\nЁж"


def probe(app, mode):
    kernel = c.WinDLL("kernel32", use_last_error=True)
    screen = sys.stdout
    handle = c.c_void_p(msvcrt.get_osfhandle(screen.fileno()))
    cp = kernel.GetConsoleOutputCP()
    if not cp:
        raise c.WinError(c.get_last_error())
    out = screen if mode != "stderr" else subprocess.PIPE
    err = screen if mode != "stdout" else subprocess.PIPE
    result = subprocess.run([app], stdout=out, stderr=err, check=True)
    if mode == "stdout":
        check_bytes(result.stderr, STDERR)
    if mode == "stderr":
        check_bytes(result.stdout, STDOUT)
    assert kernel.GetConsoleOutputCP() == cp, "Console code page changed"
    lines = {
        "both": ["Привет мир", "Ошибка", "Москва", "Киев", "ЧайЁж"],
        "stdout": ["Привет мир", "Москва", "Чай"],
        "stderr": ["Ошибка", "Киев", "Ёж"],
    }[mode]
    for row, expected in enumerate(lines):
        buf = c.create_unicode_buffer(24)
        n = c.c_ulong()
        if not kernel.ReadConsoleOutputCharacterW(handle, buf, 23, row << 16, c.byref(n)):
            raise c.WinError(c.get_last_error())
        assert buf.value.rstrip() == expected, (cp, mode, row, buf.value, expected)
    if mode == "both":
        # The final CR and Cyrillic marker must survive a multi-chunk write.
        subprocess.run([app, "long"], stdout=screen, stderr=screen, check=True)
        info = (c.c_short * 11)()
        if not kernel.GetConsoleScreenBufferInfo(handle, c.byref(info)):
            raise c.WinError(c.get_last_error())
        if not kernel.ReadConsoleOutputCharacterW(handle, buf, 5, info[3] << 16, c.byref(n)):
            raise c.WinError(c.get_last_error())
        assert buf[:5] == "Конец", buf[:5]
    return cp


def check(app):
    # Use fresh consoles so the caller's screen and settings are never touched.
    with tempfile.TemporaryDirectory() as temp:
        report = Path(temp) / "report"
        for mode in ("both", "stdout", "stderr"):
            proc = subprocess.run([sys.executable, __file__, app, mode, report],
                                  creationflags=subprocess.CREATE_NEW_CONSOLE)
            text = report.read_text(encoding="utf-8")
            if proc.returncode:
                raise AssertionError(text)
            print(mode, text)
        output = subprocess.run([app], capture_output=True, check=True)
        check_bytes(output.stdout, STDOUT)
        check_bytes(output.stderr, STDERR)
        with report.open("wb") as file:
            subprocess.run([app], stdout=file, stderr=file, check=True)
        check_bytes(report.read_bytes(), "Привет мир\nОшибка\nМосква\nКиев\nЧайЁж")
    print("UTF-8 redirection passed")


if __name__ == "__main__":
    if len(sys.argv) == 2:
        check(Path(sys.argv[1]).resolve())
    else:
        try:
            cp = probe(*sys.argv[1:3])
            Path(sys.argv[3]).write_text(f"passed on CP {cp}")
        except Exception:
            Path(sys.argv[3]).write_text(traceback.format_exc(), encoding="utf-8")
            sys.exit(1)
