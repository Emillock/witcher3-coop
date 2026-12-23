"""The name question in package/Host co-op.cmd and Join co-op.cmd, answered from a file, with w3relay.exe replaced by
a stand-in that prints its arguments. Two players with one name are one player to the server, so the launchers may
neither pass on a name the game would change nor offer the same one to everybody."""
import os
import subprocess
import sys

import pytest

PACKAGE = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "package")


def answer(tmp_path, which: str, typed: list[str], saved: str = "") -> tuple[str, str, int]:
    """Runs a launcher; returns (the name handed to the relay, name.txt afterwards, how often a name was refused)."""
    with open(os.path.join(PACKAGE, f"{which} co-op.cmd"), encoding="ascii") as f:
        script = f.read()
    script = script.replace("w3relay.exe", "call .\\relay.cmd").replace("where java >nul 2>&1 || (", "if 1==0 (")
    (tmp_path / "go.cmd").write_bytes(script.replace("\n", "\r\n").encode())
    (tmp_path / "relay.cmd").write_bytes(b"@echo RELAY %*\r\n")
    (tmp_path / "typed.txt").write_bytes("".join(line + "\r\n" for line in typed + [""]).encode())
    if saved:
        (tmp_path / "name.txt").write_bytes((saved + "\r\n").encode())
    with open(tmp_path / "typed.txt", "rb") as stdin:  # a file: from a pipe, set /p swallows several lines at once
        out = subprocess.run(["cmd", "/c", str(tmp_path / "go.cmd")], stdin=stdin, capture_output=True, timeout=20,
                             cwd=tmp_path).stdout.decode("ascii", "replace")
    relay = [line for line in out.splitlines() if line.startswith("RELAY")]
    assert len(relay) == 1, out
    return relay[0].split('--name "')[1].split('"')[0], (tmp_path / "name.txt").read_text().strip(), out.count("Use 2 to 16")


@pytest.mark.skipif(sys.platform != "win32", reason="cmd.exe scripts")
@pytest.mark.parametrize("which", ["Host", "Join"])
@pytest.mark.parametrize("typed, saved, name, refused", [
    (["Alice"], "", "Alice", 0),
    ([""], "Alice", "Alice", 0),
    (["Bob"], "Alice", "Bob", 0),
    (["", "Player", "x", "ab&echo hi", "a b", "Zoe_1"], "Player", "Zoe_1", 5),  # the old default is asked about again
    (["ThisNameIsLongerThan16", "Carl"], "", "Carl", 1),
    (["Dora"], "bad&name", "Dora", 0),
])
def test_launcher_asks_until_the_name_will_do(tmp_path, which, typed, saved, name, refused):
    assert answer(tmp_path, which, typed, saved) == (name, name, refused)
