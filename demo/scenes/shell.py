"""Shell scene, played in your real zsh: from home into the project, typing
under the lantern, a jump to the start of the line and back, and Enter gliding
to the next prompt."""

import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pty_drive import Session  # noqa: E402

go, repo = sys.argv[1], sys.argv[2]

env = dict(os.environ)
# An empty history, so nothing personal is suggested or recalled.
env["HISTFILE"] = os.path.join(os.path.dirname(go), "history")

shell = Session([env.get("SHELL", "/bin/zsh"), "-l"], os.path.dirname(repo), env)
shell.pump(3.0)            # let the shell and its plugins load
# Before recording: no alias reminders from the you-should-use plugin, if it is
# loaded; then Ctrl+L for a clean screen with just the prompt.
shell.key(" (( $+functions[disable_you_should_use] )) && disable_you_should_use\r", 0.8)
shell.key("\x0c", 0.6)
shell.wait_for_go(go)
shell.pump(0.4)

shell.type("cd " + os.path.basename(repo))
shell.pump(0.4)
shell.key("\r", 1.0)

shell.type('git commit -m "light the way"')
shell.pump(0.7)
shell.key("\x01", 0.9)     # Ctrl+A: to the start of the line
shell.key("\x05", 0.9)     # Ctrl+E: back to the end
shell.key("\r", 1.0)

shell.type("git push")     # typed, never run
shell.pump(1.6)

open(go + ".done", "w").close()
shell.hold()
