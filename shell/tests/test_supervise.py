#!/usr/bin/env python3
"""session/supervise.sh: restart with a growing pause, kept logs, nothing left behind."""
from __future__ import annotations

import fcntl
import os
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
SCRIPT = REPO / "session/supervise.sh"


def alive(pid: int) -> bool:
    try:
        return Path(f"/proc/{pid}/stat").read_text().rsplit(")", 1)[1].split()[0] != "Z"
    except OSError:
        return False


def wait_for(check, seconds=8.0):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        if check():
            return True
        time.sleep(0.03)
    return False


class Supervise(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        self.log = self.root / "x.log"
        self.pids = self.root / "pids"
        self.procs = []

    def tearDown(self):
        for proc in self.procs:
            if proc.poll() is None:
                proc.kill()
            proc.wait()
        for pid in self.started():
            if alive(pid):
                os.kill(pid, signal.SIGKILL)
        self.tmp.cleanup()

    def started(self):
        return [int(p) for p in self.pids.read_text().split()] if self.pids.exists() else []

    def program(self, body):
        path = self.root / "prog.sh"
        path.write_text(f'#!/usr/bin/env bash\necho $$ >>"{self.pids}"\n{body}\n')
        path.chmod(0o755)
        return path

    def supervise(self, program):
        proc = subprocess.Popen(["bash", str(SCRIPT), str(self.log), f"bash {program}", "--", "bash", str(program)])
        self.procs.append(proc)
        return proc

    def test_stop_ends_the_program_too(self):
        proc = self.supervise(self.program("exec sleep 60"))
        self.assertTrue(wait_for(self.started))
        time.sleep(0.1)
        proc.terminate()
        proc.wait(timeout=5)
        self.assertFalse(alive(self.started()[0]))

    def test_crash_log_is_kept_and_program_restarts(self):
        self.supervise(self.program(f'echo "run $(wc -l <"{self.pids}")"; [[ $(wc -l <"{self.pids}") -ge 2 ]] && exec sleep 60; exit 7'))
        self.assertTrue(wait_for(lambda: len(self.started()) == 2))
        self.assertTrue(wait_for(lambda: self.log.exists() and "run 2" in self.log.read_text()))
        old = (self.root / "x.log.1").read_text()
        self.assertIn("run 1", old)
        self.assertIn("code 7", old)

    def test_pause_grows(self):
        self.supervise(self.program("exit 1"))
        self.assertTrue(wait_for(lambda: len(self.started()) == 3, 10))
        text = (self.root / "x.log.1").read_text() + (self.root / "x.log.2").read_text()
        self.assertIn("restart in 1s", text)
        self.assertIn("restart in 2s", text)

    def test_stop_during_the_pause_is_immediate(self):
        proc = self.supervise(self.program("exit 1"))
        self.assertTrue(wait_for(lambda: len(self.started()) == 2))
        time.sleep(0.2)   # now in the 2 s pause
        begin = time.monotonic()
        proc.terminate()
        proc.wait(timeout=5)
        self.assertLess(time.monotonic() - begin, 1.0)
        self.assertEqual(len(self.started()), 2)

    def test_replacement_is_respected_and_stopped_at_the_end(self):
        program = self.program("while :; do sleep 0.1; done")
        proc = self.supervise(program)
        self.assertTrue(wait_for(self.started))
        other = subprocess.Popen(["bash", str(program)])   # what `mephisto restart` does
        self.procs.append(other)
        self.assertTrue(wait_for(lambda: len(self.started()) == 2))
        os.kill(self.started()[0], signal.SIGKILL)
        time.sleep(1.6)
        self.assertEqual(len(self.started()), 2, "started a second copy next to the replacement")
        proc.terminate()
        proc.wait(timeout=5)
        self.assertTrue(wait_for(lambda: not alive(self.started()[1])), "the replacement outlived the session")

    def test_two_matches_are_not_taken_for_none(self):
        # a process the shell is just starting carries the shell's command line until its exec
        program = self.program("while :; do sleep 0.1; done")
        self.supervise(program)
        self.assertTrue(wait_for(self.started))
        for count in (2, 3, 4):
            self.procs.append(subprocess.Popen(["bash", str(program)]))
            self.assertTrue(wait_for(lambda: len(self.started()) == count))
        os.kill(self.started()[0], signal.SIGKILL)
        time.sleep(2.0)
        self.assertEqual(len(self.started()), 4, "started one more copy next to the running ones")

    def test_no_second_copy_while_another_is_being_started(self):
        # `mephisto restart` holds the lock from its look for a copy until its own one is up
        program = self.program("while :; do sleep 0.1; done")
        self.supervise(program)
        self.assertTrue(wait_for(self.started))
        time.sleep(0.3)
        lock = open(f"{self.log}.lock", "w")
        fcntl.flock(lock, fcntl.LOCK_EX)
        os.kill(self.started()[0], signal.SIGKILL)
        time.sleep(1.6)   # the supervisor's pause is over: it waits for the lock
        self.assertEqual(len(self.started()), 1, "started while another start was under way")
        other = subprocess.Popen(["bash", str(program)])
        self.procs.append(other)
        self.assertTrue(wait_for(lambda: len(self.started()) == 2))
        lock.close()
        time.sleep(1.0)
        self.assertEqual(len(self.started()), 2, "started a second copy next to the replacement")

    def test_same_program_of_another_session_is_left_alone(self):
        # a test or nested session runs the live shell's command line, in a runtime dir of its own
        program = self.program("while :; do sleep 0.1; done")
        other = subprocess.Popen(["bash", str(program)], env={**os.environ, "XDG_RUNTIME_DIR": str(self.root)})
        self.procs.append(other)
        self.assertTrue(wait_for(self.started))
        proc = self.supervise(program)
        self.assertTrue(wait_for(lambda: len(self.started()) == 2))
        os.kill(self.started()[1], signal.SIGKILL)
        self.assertTrue(wait_for(lambda: len(self.started()) == 3), "waited for another session's program")
        proc.terminate()
        proc.wait(timeout=5)
        self.assertIsNone(other.poll(), "stopped another session's program")

    def test_rotate_keeps_five(self):
        for i in range(8):
            self.log.write_text(str(i))
            subprocess.run(["bash", str(SCRIPT), "--rotate", str(self.log)], check=True)
        kept = sorted(p.name for p in self.root.glob("x.log*"))
        self.assertEqual(kept, [f"x.log.{n}" for n in range(1, 6)])
        self.assertEqual((self.root / "x.log.1").read_text(), "7")


if __name__ == "__main__":
    unittest.main()
