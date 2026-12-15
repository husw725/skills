"""A retired working copy may be inspected but must not touch live services."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

import daily_update as updater


class RetiredHostTests(unittest.TestCase):
    def test_retirement_blocks_all_cli_collection_modes_before_playwright(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            shutil.copyfile(updater.__file__, root / 'daily_update.py')
            (root / '.collection-disabled').touch()
            # No configured account or real browser in this isolated CLI test.
            lib = root / 'playwright'
            lib.mkdir()
            (lib / '__init__.py').touch()
            (lib / 'sync_api.py').write_text(
                'Error = TimeoutError = Exception\n'
                'def sync_playwright(): raise AssertionError("attempted browser access")\n',
                encoding='utf-8')
            for flags in ([], ['--login'], ['--local-only'], ['--push', '--headless']):
                with self.subTest(flags=flags):
                    result = subprocess.run([sys.executable, '-X', 'utf8', str(root / 'daily_update.py'), *flags],
                                            cwd=tmp, capture_output=True, timeout=15)
                    self.assertEqual(result.returncode, 5, result.stderr)
                    self.assertFalse((root / 'data').exists())

    def test_retired_imported_entry_points_cannot_start_work(self):
        with tempfile.TemporaryDirectory() as tmp, patch.object(updater, 'BASE', tmp), \
             patch.object(updater, 'git_stuck') as git, patch.object(updater, 'sync_playwright') as browser, \
             patch.object(updater, 'notify_once') as notify, patch.object(updater, 'log'):
            (Path(tmp) / '.collection-disabled').touch()
            self.assertEqual(updater.run(True, False), 5)
            driver = Mock()
            with self.assertRaises(RuntimeError):
                updater.do_login(driver)
            driver.chromium.launch_persistent_context.assert_not_called()
            git.assert_not_called()
            browser.assert_not_called()
            notify.assert_not_called()
