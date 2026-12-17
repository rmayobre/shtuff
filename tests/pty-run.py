#!/usr/bin/env python3
"""Runs a terminal test under a pseudo-terminal (spec 009).

Usage: pty-run.py STEPS_FILE LIMIT_SECONDS COMMAND [ARGS...]

Starts COMMAND in an 80x24 pseudo-terminal and follows STEPS_FILE, one step per line:
  expect TEXT     wait up to 5 seconds for TEXT after the previous match
  send TEXT       type TEXT followed by Enter
  send-raw TEXT   type TEXT without Enter; ^D is Ctrl-D, ^C is Ctrl-C
  wait-hidden     wait up to 5 seconds until the terminal stops echoing typed input,
                  so a key sent next reaches a hidden read that is fully set up
  exit CODE       check that the command finishes with CODE
Blank lines and lines starting with # are ignored.

Matching uses cleaned text: ANSI escape codes are removed and carriage returns become
line breaks. On failure it prints the failed step and the cleaned transcript, and exits 1.
"""

import errno
import fcntl
import os
import pty
import re
import select
import signal
import struct
import sys
import termios
import time

EXPECT_SECONDS = 5
ROWS, COLS = 24, 80
ANSI = re.compile(r"\x1b\[[0-?]*[ -/]*[@-~]|\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)|\x1b[@-Z\\-_]")


def clean(raw):
    text = raw.decode("utf-8", errors="replace")
    text = ANSI.sub("", text)
    return text.replace("\r\n", "\n").replace("\r", "\n")


def parse_steps(path):
    steps = []
    with open(path, encoding="utf-8") as handle:
        for number, line in enumerate(handle, 1):
            line = line.rstrip("\n")
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            verb, _, arg = line.partition(" ")
            if verb not in ("expect", "send", "send-raw", "wait-hidden", "exit"):
                sys.exit("pty-run: %s:%d: unknown step: %s" % (path, number, verb))
            if verb == "exit" and not arg.strip().isdigit():
                sys.exit("pty-run: %s:%d: exit needs a number" % (path, number))
            steps.append((number, verb, arg))
    return steps


def keys(text):
    return text.replace("^D", "\x04").replace("^C", "\x03").encode("utf-8")


class Session:
    def __init__(self, argv):
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            # A terminal session starts with the default signal handling. The runner
            # or CI may have started this script with some signals ignored, which a
            # non-interactive shell cannot trap again (POSIX), so reset them here.
            for number in (signal.SIGINT, signal.SIGQUIT, signal.SIGTERM, signal.SIGHUP):
                signal.signal(number, signal.SIG_DFL)
            try:
                os.execvp(argv[0], argv)
            except OSError as exc:
                os.write(2, ("pty-run: cannot run %s: %s\n" % (argv[0], exc)).encode())
            os._exit(127)
        fcntl.ioctl(self.fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
        self.raw = b""
        self.matched = 0
        self.status = None

    def read(self, timeout):
        """Reads what is available within timeout. Returns False at end of output."""
        ready, _, _ = select.select([self.fd], [], [], timeout)
        if not ready:
            return True
        try:
            chunk = os.read(self.fd, 4096)
        except OSError as exc:
            if exc.errno == errno.EIO:
                return False
            raise
        if not chunk:
            return False
        self.raw += chunk
        return True

    def expect(self, text):
        deadline = time.monotonic() + EXPECT_SECONDS
        while True:
            found = clean(self.raw).find(text, self.matched)
            if found >= 0:
                self.matched = found + len(text)
                return True
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                return False
            if not self.read(min(remaining, 0.1)):
                found = clean(self.raw).find(text, self.matched)
                if found >= 0:
                    self.matched = found + len(text)
                    return True
                return False

    def wait_hidden(self):
        """Waits until echo is off on the terminal (the master shows the slave's modes)."""
        deadline = time.monotonic() + EXPECT_SECONDS
        while time.monotonic() < deadline:
            if not termios.tcgetattr(self.fd)[3] & termios.ECHO:
                return True
            self.read(0.02)
        return False

    def send(self, data):
        os.write(self.fd, data)

    def wait(self):
        """Drains output until the command exits, then returns its exit code."""
        if self.status is None:
            while self.read(0.1):
                done, status = os.waitpid(self.pid, os.WNOHANG)
                if done:
                    self.status = status
                    break
            if self.status is None:
                _, self.status = os.waitpid(self.pid, 0)
            while self.read(0.05):
                pass
        if os.WIFSIGNALED(self.status):
            return 128 + os.WTERMSIG(self.status)
        return os.WEXITSTATUS(self.status)

    def close(self):
        if self.status is None:
            try:
                os.kill(self.pid, signal.SIGKILL)
                _, self.status = os.waitpid(self.pid, 0)
            except OSError:
                pass


def main():
    if len(sys.argv) < 4:
        sys.exit("usage: pty-run.py STEPS_FILE LIMIT_SECONDS COMMAND [ARGS...]")
    steps = parse_steps(sys.argv[1])
    session = Session(sys.argv[3:])

    def on_terminate(signum, _frame):
        # The runner's time limit ended the test: show what came back so far.
        session.close()
        print("ended by the runner's time limit; transcript so far (cleaned):")
        print(clean(session.raw), flush=True)
        os._exit(128 + signum)

    signal.signal(signal.SIGTERM, on_terminate)
    failed = None
    try:
        for number, verb, arg in steps:
            if verb == "expect":
                if not session.expect(arg):
                    failed = "line %d: expect %s (not seen within %ds)" % (number, arg, EXPECT_SECONDS)
            elif verb == "wait-hidden":
                if not session.wait_hidden():
                    failed = "line %d: wait-hidden (echo still on after %ds)" % (number, EXPECT_SECONDS)
            elif verb == "send":
                session.send(keys(arg) + b"\r")
            elif verb == "send-raw":
                session.send(keys(arg))
            elif verb == "exit":
                code = session.wait()
                if code != int(arg):
                    failed = "line %d: exit %s (got %d)" % (number, arg, code)
            if failed:
                break
        else:
            session.wait()
    finally:
        session.close()
    if failed:
        print("failed step: " + failed)
        print("transcript (cleaned):")
        print(clean(session.raw))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
