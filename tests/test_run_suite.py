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


def test_a_bot_that_failed_and_ended_the_session_is_quoted():
    logs = {0: "1 SCENARIO trade start entry=0\n2 PASS condition met\n3 SCENARIO kill_loot start entry=1\n",
            1: "1 SCENARIO trade start entry=0\n2 SCENARIO kill_loot start entry=1\n3 FAIL the copy left nothing\n4 QUIT 1\n"}
    assert run_test.cut_short(logs, "kill_loot") == "BotB: FAIL the copy left nothing"
    assert run_test.cut_short(logs, "scene_follow") == "not run (the session ended first)"
    assert run_test.cut_short({0: logs[0]}, "kill_loot") == "the session ended while it ran"
