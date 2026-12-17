import contextlib
import io
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import daily_update as updater
from analytics_v2 import atomic_json, shift, validate_range
from report_codec import encode_payload
from report_v2 import build_payload
from test_analytics_v2 import sample


DAY = '2026-11-08'


class S3OnlyTests(unittest.TestCase):
    def setUp(self):
        stack = contextlib.ExitStack()
        self.addCleanup(stack.close)
        self.base = Path(stack.enter_context(tempfile.TemporaryDirectory()))
        stack.enter_context(patch.object(updater, 'BASE', str(self.base)))
        stack.enter_context(patch.dict(updater.CFG, dict(
            git_push=False, s3_publish=True, headless=True, dingtalk_webhook='',
            s3_report_path='report/tt_drama'), clear=True))
        for name in ('sync_playwright', 'run_git', 'sync_pages_repo', 'alert_clear_all', 'log'):
            setattr(self, name, stack.enter_context(patch.object(updater, name)))

    def make_report(self):
        root = self.base / 'data/v2'
        manifest = dict(schema=2, latest=DAY, periods={})
        for n in (7, 30):
            for previous in (False, True):
                end = shift(DAY, -n) if previous else DAY
                start = shift(end, 1-n)
                record = validate_range(start, end, *sample(start, end))
                name = f'{start}_{end}.json'
                manifest['periods'][('previous' if previous else 'last') + str(n)] = name
                atomic_json(root / 'periods' / name, record)
        atomic_json(root / f'days/{DAY}.json', validate_range(DAY, DAY, *sample()))
        atomic_json(root / 'institution_daily.json', {DAY: 130})
        atomic_json(root / 'latest.json', manifest)
        payload = build_payload(self.base)
        self.write_html(payload)
        return payload

    def write_html(self, payload):
        (self.base / 'report.html').write_text(
            'const DATA = decodeReportData(' + encode_payload(payload) + ');', encoding='utf-8')

    def test_scheduled_publication_without_git(self):
        for success in (True, False):
            with self.subTest(success=success), patch.object(updater, 'sync_s3', return_value=success) as upload:
                self.assertEqual(updater.publish_report(DAY, False, None), 0 if success else 4)
                upload.assert_called_once_with(DAY)
        self.run_git.assert_not_called()
        self.sync_pages_repo.assert_not_called()
        self.alert_clear_all.assert_called_once()

    def test_missing_path_is_a_failure_when_requested(self):
        updater.CFG['s3_report_path'] = ' / '
        self.assertEqual(updater.publish_report(DAY, False, None), 4)
        self.assertEqual(updater.main(['--publish-s3-only']), 4)
        self.alert_clear_all.assert_not_called()

    def test_local_only_overrides_both_publish_flags(self):
        updater.CFG.update(git_push=True, dingtalk_webhook='test')
        with patch.object(updater, 'sync_s3') as upload, patch.object(
                updater, 'run', side_effect=lambda push, headless: updater.publish_report(DAY, push, None)):
            self.assertEqual(updater.main(['--local-only']), 0)
            upload.assert_not_called()
            self.run_git.assert_not_called()
            self.sync_pages_repo.assert_not_called()
            self.assertFalse(updater.CFG['dingtalk_webhook'])

    def test_legacy_git_requires_opt_in(self):
        with patch.object(updater, 'run', return_value=0) as run:
            updater.main([])
            run.assert_called_once_with(False, True)
            updater.main(['--push'])
            run.assert_called_with(True, True)
            updater.CFG['git_push'] = True
            updater.main([])
            run.assert_called_with(True, True)

    def test_existing_report_upload_uses_no_browser_or_git(self):
        updater.CFG.update(s3_publish=False, git_push=True)
        self.make_report()
        with patch.object(updater, 'sync_s3', return_value=True) as upload:
            self.assertEqual(updater.main(['--publish-s3-only']), 0, self.log.mock_calls)
            upload.assert_called_once_with(DAY)
            upload.return_value = False
            self.assertEqual(updater.main(['--publish-s3-only']), 4)
        self.sync_playwright.assert_not_called()
        self.run_git.assert_not_called()
        self.sync_pages_repo.assert_not_called()

    def test_refuse_missing_or_stale_report_and_failed_audit(self):
        with patch.object(updater, 'sync_s3') as upload:
            self.assertEqual(updater.main(['--publish-s3-only']), 4)
            payload = self.make_report()
            with patch('analytics_v2.audit_data', return_value=(5, ['bad data'])):
                self.assertEqual(updater.main(['--publish-s3-only']), 4)
            self.write_html(dict(payload, dataThrough='2026-11-07'))
            self.assertEqual(updater.main(['--publish-s3-only']), 4)
            payload['daily'][-1]['qv'] += 1
            self.write_html(payload)
            self.assertEqual(updater.main(['--publish-s3-only']), 4)
            upload.assert_not_called()

    def test_disabled_host_cannot_publish(self):
        (self.base / '.collection-disabled').touch()
        with patch.object(updater, 'sync_s3') as upload:
            self.assertEqual(updater.main(['--publish-s3-only']), 5)
            upload.assert_not_called()

    def test_publish_command_rejects_other_modes(self):
        for option in ('--login', '--push', '--audit', '--local-only', '--headless'):
            with self.subTest(option=option), contextlib.redirect_stderr(io.StringIO()), \
                    self.assertRaises(SystemExit) as result:
                updater.main(['--publish-s3-only', option])
            self.assertEqual(result.exception.code, 2)
