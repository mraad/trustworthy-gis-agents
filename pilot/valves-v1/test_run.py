import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent


class PilotTest(unittest.TestCase):
    def test_baseline_and_partial_response(self):
        command = [sys.executable, str(ROOT / "run.py")]
        baseline = subprocess.run(command, capture_output=True, text=True, check=True)
        self.assertIn("Decision mismatches: 0", baseline.stdout)
        with tempfile.TemporaryDirectory() as directory:
            candidate = Path(directory) / "first-page.csv"
            candidate.write_text("id,outcome\nV-01,include\nV-02,exclude\n")
            partial = subprocess.run([*command, str(candidate)], capture_output=True, text=True)
        self.assertEqual(partial.returncode, 1)
        self.assertIn("Recall: 1/3 (33.3%)", partial.stdout)
        self.assertIn("V-05: expected refer, returned missing", partial.stdout)
        self.assertIn("Decision mismatches: 5", partial.stdout)


if __name__ == "__main__":
    unittest.main()
