# Game-free tests of w3relay over the mock Steam DLL: "Join" passes over a friend whose Spacewar lobby is another
# game's, and closing the host's window tells the friends at once. Prints RESULT: PASS/FAIL.
# Usage: lobby_test.py [path of another w3relay.exe]
import ctypes
import os
import shutil
import subprocess
import sys
import tempfile
import time
from ctypes import wintypes

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from selftest import relay_dir, start_relay  # noqa: E402

EXE = sys.argv[1] if len(sys.argv) > 1 else None
user32 = ctypes.WinDLL("user32", use_last_error=True)


def make_dir(root, name):
    d = relay_dir(root, name)
    if EXE:
        shutil.copy2(EXE, os.path.join(d, "w3relay.exe"))
    return d


def wait_for(root, name, marker, seconds):
    """Seconds until the relay's log holds marker, or None."""
    t0 = time.time()
    while time.time() - t0 < seconds:
        with open(os.path.join(root, name, "relay.log"), errors="replace") as f:
            if marker in f.read():
                return time.time() - t0
        time.sleep(0.1)
    return None


def stop(*relays):
    for p in relays:
        if p.poll() is None:
            p.kill()
        p.wait(5)


def write(mock_dir, files):
    for name, text in files.items():
        with open(os.path.join(mock_dir, name), "w") as f:
            f.write(text)


def passes_over_other_games(root):
    mock_dir = os.path.join(root, "mocksteam")
    os.makedirs(mock_dir)
    # 1000 comes first in the friend list: in a lobby of some other game that uses Spacewar
    # 1001's lobby is gone already, as Steam can still say for a while after it closed
    write(mock_dir, {"user_1000.port": "1", "user_1000.name": "OtherGame", "user_1000.game": "77",
                     "lobby_77.owner": "1000", "lobby_77.members": "1000\n",
                     "user_1001.port": "1", "user_1001.name": "Gone", "user_1001.game": "78"})
    host = start_relay(make_dir(root, "host"), mock_dir, 1002, "Host", ["host", "--server-port", "42010", "--no-invite"])
    time.sleep(1)
    join = start_relay(make_dir(root, "join"), mock_dir, 1003, "Friend", ["join", "--local-port", "42110"])
    took = wait_for(root, "join", "Joined Host's game", 15)
    stop(join, host)
    print(f"past two other lobbies: {'joined after %.1f s' % took if took is not None else 'NOT joined in 15 s'}")
    return took is not None


def window_of(pids):
    """The console window of one of these processes."""
    found = []

    @ctypes.WINFUNCTYPE(wintypes.BOOL, wintypes.HWND, wintypes.LPARAM)
    def each(hwnd, _):
        name = ctypes.create_unicode_buffer(64)
        user32.GetClassNameW(hwnd, name, 64)
        pid = wintypes.DWORD()
        user32.GetWindowThreadProcessId(hwnd, ctypes.byref(pid))
        if name.value == "ConsoleWindowClass" and pid.value in pids:
            found.append(hwnd)
        return True

    user32.EnumWindows(each, 0)
    return found[0] if found else None


def children(pid):
    out = subprocess.run(["powershell", "-NoProfile", "-Command",
                          f"(Get-CimInstance Win32_Process -Filter 'ParentProcessId={pid}').ProcessId"],
                         capture_output=True, text=True).stdout
    return [int(x) for x in out.split()]


def closed_window_says_goodbye(root):
    mock_dir = os.path.join(root, "mocksteam")
    os.makedirs(mock_dir)
    d = make_dir(root, "host")
    env = dict(os.environ, MOCK_STEAM_DIR=mock_dir, MOCK_STEAM_ID="1001", MOCK_STEAM_NAME="Host")
    hidden = subprocess.STARTUPINFO(dwFlags=subprocess.STARTF_USESHOWWINDOW, wShowWindow=subprocess.SW_HIDE)
    # conhost by name: a real console window, also where Windows Terminal is the default
    host = subprocess.Popen(["conhost.exe", os.path.join(d, "w3relay.exe"), "host", "--server-port", "42020", "--no-invite"],
                            cwd=d, env=env, startupinfo=hidden, creationflags=subprocess.CREATE_NEW_CONSOLE)
    time.sleep(1.5)
    join = start_relay(make_dir(root, "join"), mock_dir, 1002, "Friend", ["join", "--local-port", "42120"])
    pids = [host.pid, *children(host.pid)]
    window = window_of(pids)
    joined = wait_for(root, "join", "Joined Host's game", 10)
    time.sleep(2)   # the host has heard the friend's keep-alives by now
    took = None
    if window and joined is not None:
        user32.PostMessageW(wintypes.HWND(window), 0x0010, 0, 0)   # WM_CLOSE, what the X sends
        took = wait_for(root, "join", "The host closed the game.", 10)
    stop(join, host)
    print(f"closed window: console found {bool(window)}, joined {joined is not None}, "
          + (f"the friend was told after {took:.1f} s" if took is not None else "the friend was NOT told in 10 s"))
    return took is not None


def main():
    ok = True
    for test in (passes_over_other_games, closed_window_says_goodbye):
        root = tempfile.mkdtemp(prefix="w3relay-lobby-")
        try:
            ok = test(root) and ok
        finally:
            shutil.rmtree(root, ignore_errors=True)
    print("RESULT: " + ("PASS" if ok else "FAIL"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
