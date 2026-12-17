"""The platform calendar and its YYYY-MM-DD queries must refer to the same day."""
import unittest
from unittest.mock import Mock, patch

import daily_update as updater


class BrowserTimezoneTests(unittest.TestCase):
    def test_browser_and_fallback_open_the_same_utc_profile(self):
        for headless, fallback in ((False, False), (True, True)):
            with self.subTest(headless=headless, fallback=fallback), \
                 patch.object(updater, 'collection_disabled', return_value=False), \
                 patch.dict(updater.CFG, browser_channel='chrome'), patch.object(updater, 'log'):
                driver, context, page = Mock(), Mock(), Mock()
                context.pages = [page]
                launch = driver.chromium.launch_persistent_context
                launch.side_effect = [RuntimeError('Chrome unavailable'), context] if fallback else [context]
                self.assertEqual(updater.open_page(driver, headless), (context, page))
                self.assertEqual(launch.call_count, 2 if fallback else 1)
                for call in launch.call_args_list:
                    self.assertEqual(call.args, (updater.PROFILE,))
                    self.assertEqual(call.kwargs['timezone_id'], 'UTC')
                    self.assertEqual(call.kwargs['headless'], headless)
                page.goto.assert_called_once()
