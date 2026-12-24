"""Tests for the suite runner (run_suite.py) without starting a game."""
import os
import sys

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, HERE)
import run_suite  # noqa: E402
import run_test  # noqa: E402


def test_the_gwent_matrix_runs_on_the_save_it_was_given(monkeypatch, tmp_path):
    (tmp_path / "runs").mkdir()
    for sessions in (True, False):
        commands = []
        monkeypatch.setattr(run_suite.subprocess, "run", lambda command, **_: commands.append(command))
        monkeypatch.setattr(run_suite, "WORK", str(tmp_path))
        run_suite.run_gwent_matrix("test", sessions, "ManualSave_x")
        assert commands
        for command in commands:
            assert command[command.index("--save") + 1] == "ManualSave_x"


def test_every_suite_scenario_that_waits_for_its_member_gets_the_time():
    for name in ("party_rules", "gwent_bet"):
        assert name in run_suite.FRESH
        assert run_test.default_duration(name) == 300
