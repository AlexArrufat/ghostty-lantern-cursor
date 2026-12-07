"""Drive a real program in a pseudo-terminal for a demo scene: its output goes
to this terminal, and keystrokes are typed into it at human speed. So the
recording shows the real shell, with its prompt and plugins."""

import fcntl
import os
import pty
import random
import select
import sys
import termios
import time


class Session:
    def __init__(self, argv, cwd, env):
        # The program gets this terminal's size.
        size = fcntl.ioctl(sys.stdout.fileno(), termios.TIOCGWINSZ, b"\0" * 8)
        self.pid, self.fd = pty.fork()
        if self.pid == 0:
            fcntl.ioctl(0, termios.TIOCSWINSZ, size)
            os.chdir(cwd)
            os.execvpe(argv[0], argv, env)

    def pump(self, seconds):
        """Copy the program's output to the screen for a while."""
        end = time.monotonic() + seconds
        while True:
            left = end - time.monotonic()
            if left <= 0:
                return
            ready, _, _ = select.select([self.fd], [], [], left)
            if ready:
                try:
                    data = os.read(self.fd, 65536)
                except OSError:
                    return
                os.write(sys.stdout.fileno(), data)

    def key(self, keys, after=0.0):
        os.write(self.fd, keys.encode())
        self.pump(after)

    def type(self, text):
        """Type text one key at a time, with a natural, uneven rhythm."""
        for ch in text:
            self.key(ch, random.uniform(0.07, 0.13))

    def wait_for_go(self, go):
        """Tell record.sh the opening screen is ready, then keep it live until
        record.sh starts recording."""
        open(go + ".ready", "w").close()
        while not os.path.exists(go):
            self.pump(0.02)

    def hold(self):
        """Keep the screen as it is until the recording is closed."""
        while True:
            self.pump(1.0)
