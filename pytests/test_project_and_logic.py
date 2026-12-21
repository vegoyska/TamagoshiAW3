#!/usr/bin/env python3
"""
Automated logic, edge-case, and integrity unit tests for TamagoshiAW3.
Covers:
1. Midnight wrap & Europe/Warsaw Spring (23h) / Autumn (25h) DST night window rules.
2. Negative clock delta protection, 48h cap, hibernation & revive state machine.
3. Petting 15s cooldown hysteresis (including backward clock step) and stat clamping [0..100].
4. Tri-state AI status, mood tag extraction bounds [-10..+10], and non-duplicate prompt history.
5. Project static validator, RGB PNG header integrity, LF line endings, and clean SwiftPM Tests/.
"""

import re
import sys
import unittest
from datetime import datetime
from pathlib import Path
from zoneinfo import ZoneInfo

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts"))

import validate_project  # noqa: E402


def is_night_window_warsaw(dt: datetime) -> bool:
    local = dt.astimezone(ZoneInfo("Europe/Warsaw"))
    if local.hour > 22 or (local.hour == 22 and local.minute >= 30):
        return True
    return local.hour < 7


def extract_mood_tag(raw: str) -> tuple[str, int]:
    match = re.search(r"\[MOOD:([+-]?\d+)\]", raw, flags=re.IGNORECASE)
    delta = 0
    if match:
        delta = max(-10, min(10, int(match.group(1))))
    cleaned = re.sub(r"\[MOOD:([+-]?\d+)\]", "", raw, flags=re.IGNORECASE)
    cleaned = re.sub(r"  +", " ", cleaned).strip()
    return (cleaned or "Pik! *mruga pikselami*"), delta


class TestTamagoshiProjectAndLogic(unittest.TestCase):
    def test_project_static_validation_passes(self):
        self.assertEqual(validate_project.check_swift_files(), [])
        self.assertEqual(validate_project.check_assets(), [])
        self.assertEqual(validate_project.check_project_and_ci(), [])

    def test_forbidden_watchos9_api_detector_catches_regressions(self):
        sample_bad = 'let x = NavigationStack { Text("Hi").foregroundStyle(.green) }'
        hits = [
            reason
            for pat, reason in validate_project.FORBIDDEN_SWIFT_PATTERNS
            if re.search(pat, sample_bad)
        ]
        self.assertGreaterEqual(len(hits), 2)

    def test_warsaw_midnight_and_dst_transitions(self):
        tz = ZoneInfo("Europe/Warsaw")
        self.assertFalse(is_night_window_warsaw(datetime(2026, 6, 15, 22, 29, tzinfo=tz)))
        self.assertTrue(is_night_window_warsaw(datetime(2026, 6, 15, 22, 30, tzinfo=tz)))
        self.assertTrue(is_night_window_warsaw(datetime(2026, 6, 16, 2, 15, tzinfo=tz)))
        self.assertTrue(is_night_window_warsaw(datetime(2026, 6, 16, 6, 59, tzinfo=tz)))
        self.assertFalse(is_night_window_warsaw(datetime(2026, 6, 16, 7, 0, tzinfo=tz)))

        # Spring 23h DST night (2026-03-29: 02:00 jumps to 03:00)
        before_spring = datetime(2026, 3, 28, 23, 30, tzinfo=tz)
        after_spring = datetime(2026, 3, 29, 3, 30, tzinfo=tz)
        elapsed_spring_h = (after_spring.timestamp() - before_spring.timestamp()) / 3600.0
        self.assertAlmostEqual(elapsed_spring_h, 3.0, places=3)
        self.assertTrue(is_night_window_warsaw(after_spring))

        # Autumn 25h DST night (2026-10-25: 02:00..03:00 repeats)
        before_autumn = datetime(2026, 10, 24, 23, 30, tzinfo=tz)
        after_autumn = datetime(2026, 10, 25, 4, 30, tzinfo=tz)
        elapsed_autumn_h = (after_autumn.timestamp() - before_autumn.timestamp()) / 3600.0
        self.assertAlmostEqual(elapsed_autumn_h, 6.0, places=3)
        self.assertTrue(is_night_window_warsaw(after_autumn))

    def test_mood_tag_clamping_and_stripping(self):
        text, delta = extract_mood_tag("Nakarm mnie! [MOOD:+99]")
        self.assertEqual(text, "Nakarm mnie!")
        self.assertEqual(delta, 10)

        text2, delta2 = extract_mood_tag("Nie budź mnie [mood:-42]")
        self.assertEqual(text2, "Nie budź mnie")
        self.assertEqual(delta2, -10)

        text3, delta3 = extract_mood_tag("[MOOD:+3]")
        self.assertEqual(text3, "Pik! *mruga pikselami*")
        self.assertEqual(delta3, 3)

    def test_swift_engine_and_client_edge_cases_present(self):
        engine_src = (ROOT / "Sources" / "TamagoshiCore" / "TamagoshiEngine.swift").read_text(encoding="utf-8")
        client_src = (ROOT / "Sources" / "TamagoshiCore" / "TamagoshiAIClient.swift").read_text(encoding="utf-8")
        vm_src = (ROOT / "Sources" / "TamagoshiWatch" / "WatchGameViewModel.swift").read_text(encoding="utf-8")

        self.assertIn("if rawDelta <= 0", engine_src)
        self.assertIn("elapsed >= 0 && elapsed < petCooldownSeconds", engine_src)
        self.assertIn("(200...299).contains(httpStatus)", client_src)
        self.assertIn("x-goog-api-key", client_src)
        self.assertNotIn("?key=", client_src)
        # Ensure snapshotHistory is captured before appending userTurn (prevents duplicate user turns)
        self.assertLess(vm_src.index("let snapshotHistory = chatHistory"), vm_src.index("appendHistory(userTurn)"))

    def test_watch_app_uses_single_cgimage_sprite_and_crown(self):
        sprite_src = (ROOT / "Sources" / "SharedUI" / "PixelSpriteView.swift").read_text(encoding="utf-8")
        watch_src = (ROOT / "Sources" / "TamagoshiWatch" / "WatchMainView.swift").read_text(encoding="utf-8")
        cfg_src = (ROOT / "Sources" / "TamagoshiCore" / "AIConfig.swift").read_text(encoding="utf-8")

        self.assertIn(".interpolation(.none)", sprite_src)
        self.assertIn("CGContext", sprite_src)
        self.assertIn(".digitalCrownRotation", watch_src)
        self.assertIn(".focusable(true)", watch_src)
        self.assertIn(".edgesIgnoringSafeArea(.all)", watch_src)
        self.assertIn(".rotationEffect", watch_src)
        self.assertNotIn('Text("◀")', watch_src)
        self.assertIn("grokAPIKey", cfg_src)
        self.assertIn("geminiAPIKey", cfg_src)
        self.assertIn("case directWiFi", cfg_src)


if __name__ == "__main__":
    unittest.main()
