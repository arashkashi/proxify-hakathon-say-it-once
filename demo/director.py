#!/usr/bin/env python3
"""Runs Claude Code in this terminal and types the demo prompts for you.

Press Ctrl-] to type the next beat. Everything else you type goes to Claude as usual.
A beat is only typed when Claude is ready for it: after a prompt, once the turn has finished
(read from the session transcript); after start-up or a "!" command, once the screen has settled.
Pressed too early, Ctrl-] rings the bell and the window title says why; nothing is typed.
A beat "/exit" ends the session; the director then starts a fresh Claude session.
"""
import fcntl, glob, json, os, pty, random, re, select, signal, struct, sys, termios, time, tty
from datetime import datetime, timezone

HOTKEY = b"\x1d"          # Ctrl-]
SETTLE = 1.5              # seconds of quiet output that count as "settled"
STUCK = 25.0              # a turn with no screen output for this long is over (e.g. interrupted)


def load_beats(path):
    with open(path) as f:
        return [l.rstrip("\n") for l in f if l.strip() and not l.startswith("#")]


def winsize():
    try:
        return fcntl.ioctl(sys.stdin.fileno(), termios.TIOCGWINSZ, b"\0" * 8)
    except OSError:
        return struct.pack("HHHH", 40, 120, 0, 0)


def transcript_dir():
    cwd = os.path.realpath(os.getcwd())
    return os.path.expanduser("~/.claude/projects/" + re.sub(r"[^A-Za-z0-9]", "-", cwd))


def utc_iso(t):
    return datetime.fromtimestamp(t, timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.%f")[:-3] + "Z"


def turn_finished(since):
    """True when a session transcript shows a turn that ended after `since`."""
    stamp = utc_iso(since)
    for f in glob.glob(os.path.join(transcript_dir(), "*.jsonl")):
        if os.path.getmtime(f) < since - 1:
            continue
        try:
            lines = open(f, encoding="utf-8").read().splitlines()[-60:]
        except OSError:
            continue
        for line in lines:
            try:
                d = json.loads(line)
            except ValueError:
                continue
            if d.get("type") == "system" and d.get("subtype") in ("stop_hook_summary", "turn_duration") \
                    and d.get("timestamp", "") >= stamp:
                return True
    return False


class Director:
    def __init__(self, argv, beats):
        self.argv, self.beats, self.i = argv, beats, 0
        self.last_output = time.time()
        self.waiting = None       # None, ("turn", t) or ("settle", t)

    def title(self, text):
        os.write(sys.stdout.fileno(), ("\x1b]0;" + text + "\x07").encode())

    def next_label(self):
        if self.i >= len(self.beats):
            return "demo done"
        return f"next {self.i + 1}/{len(self.beats)}: {self.beats[self.i][:50]}"

    def ready(self):
        now = time.time()
        quiet = now - self.last_output
        if self.waiting is None:
            return quiet >= SETTLE
        kind, since = self.waiting
        if kind == "settle":
            ok = now - since > 1.0 and quiet >= SETTLE
        else:
            ok = (turn_finished(since) and quiet >= 0.8) or quiet >= STUCK
        if ok:
            self.waiting = None
        return ok

    def type_beat(self, master):
        beat = self.beats[self.i]
        self.i += 1
        for ch in beat:
            os.write(master, ch.encode())
            time.sleep(0.018 + random.random() * 0.03)
        time.sleep(0.4)
        os.write(master, b"\r")
        if beat.startswith("/exit"):
            self.waiting = ("settle", time.time())
        elif beat.startswith("!"):
            self.waiting = ("settle", time.time())
        else:
            self.waiting = ("turn", time.time())
        # Key presses made while typing must not fire the next beat.
        termios.tcflush(sys.stdin.fileno(), termios.TCIFLUSH)
        self.title("Claude is working… " + self.next_label())

    def run_session(self):
        pid, master = pty.fork()
        if pid == 0:
            os.execvp(self.argv[0], self.argv)
        fcntl.ioctl(master, termios.TIOCSWINSZ, winsize())
        signal.signal(signal.SIGWINCH, lambda *_: fcntl.ioctl(master, termios.TIOCSWINSZ, winsize()))
        self.last_output = time.time()
        self.waiting = ("settle", time.time())
        stdin = sys.stdin.fileno()
        while True:
            try:
                r, _, _ = select.select([master, stdin], [], [], 0.5)
            except InterruptedError:
                continue
            if master in r:
                try:
                    data = os.read(master, 65536)
                except OSError:
                    data = b""
                if not data:
                    break
                self.last_output = time.time()
                os.write(sys.stdout.fileno(), data)
            if stdin in r:
                data = os.read(stdin, 1024)
                if HOTKEY in data:
                    data = data.replace(HOTKEY, b"")
                    if self.i >= len(self.beats):
                        self.title("demo done")
                    elif self.ready():
                        self.type_beat(master)
                    else:
                        os.write(sys.stdout.fileno(), b"\x07")
                        self.title("Wait: Claude is still working… " + self.next_label())
                if data:
                    os.write(master, data)
        os.waitpid(pid, 0)

    def main(self):
        old = termios.tcgetattr(sys.stdin.fileno())
        tty.setraw(sys.stdin.fileno())
        try:
            while True:
                self.title("Ready. " + self.next_label())
                self.run_session()
                if self.i >= len(self.beats):
                    break
                os.write(sys.stdout.fileno(), b"\x1b[2J\x1b[H")  # clear the screen for the fresh session
                termios.tcflush(sys.stdin.fileno(), termios.TCIFLUSH)
                time.sleep(0.5)
        finally:
            termios.tcsetattr(sys.stdin.fileno(), termios.TCSADRAIN, old)
        print("\r\nDemo finished.")


if __name__ == "__main__":
    Director(sys.argv[2:], load_beats(sys.argv[1])).main()
