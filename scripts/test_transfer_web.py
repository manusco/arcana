import ftplib
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import Mock, call

from transfer_web import plan, upload


def transfer(root, base, ftp):
    upload(ftp, plan(root, base))


class TransferTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve() / 'web-release'
        self.root.mkdir()
        (self.root / 'index.html').write_text('<base href="/">')
        for name in ['flutter_bootstrap.js', 'main.dart.js', '.htaccess', '.last_build_id']:
            (self.root / name).write_bytes(b'test')
        (self.root / 'assets').mkdir()
        (self.root / 'assets/logo.png').write_bytes(b'png')
        self.ftp = Mock(spec=ftplib.FTP_TLS)
        self.ftp.cwd.side_effect = lambda path: setattr(self.ftp.pwd, 'return_value', path)

    def test_existing_base_only_and_atomic_per_file_uploads(self):
        self.ftp.cwd.side_effect = [None, ftplib.error_perm('550 missing'), None, None, None]
        self.ftp.pwd.side_effect = ['/arcana', '/arcana/assets', '/arcana/assets', '/arcana/']
        transfer(self.root, '/arcana/', self.ftp)
        self.assertEqual(self.ftp.mock_calls[:2], [call.cwd('/arcana/'), call.pwd()])
        self.ftp.mkd.assert_called_once_with('/arcana/assets')
        renamed = []
        for method, args, _ in self.ftp.mock_calls:
            self.assertIn(method, {'cwd', 'pwd', 'mkd', 'storbinary', 'rename'})
            if method == 'cwd':
                self.assertIn(args[0], {'/arcana/', '/arcana/assets'})
            if method == 'storbinary':
                self.assertRegex(args[0], r'^STOR /arcana/(assets/)?\.arcana-upload-[a-f0-9]+$')
            if method == 'rename':
                self.assertEqual(Path(args[0]).parent, Path(args[1]).parent)
                renamed.append(args[1])
        self.assertEqual([x.args[0][5:] for x in self.ftp.storbinary.call_args_list],
                         [x.args[0] for x in self.ftp.rename.call_args_list])
        self.assertEqual(renamed[-1], '/arcana/index.html')
        self.assertCountEqual(renamed, ['/arcana/' + name for name in
                              ['index.html', '.htaccess', 'flutter_bootstrap.js', 'main.dart.js', 'assets/logo.png']])

    def test_no_remote_commands_for_invalid_bases_or_unsafe_files(self):
        for base in ['', '/', '/arcana', '/arcana/../', '/other/', 'arcana/', '/play/arcana/']:
            with self.subTest(base=base), self.assertRaises(ValueError):
                transfer(self.root, base, self.ftp)
        for name in ['.env', '.git', '.ftp-deploy-sync-state.json', '..\\x', 'bad\r\nDELE', 'x%2fy', 'name:123', '-opt']:
            path = self.root / 'assets' / name
            path.touch()
            with self.subTest(name=name), self.assertRaises(ValueError):
                transfer(self.root, '/arcana/', self.ftp)
            path.unlink()
        (self.root / 'index.html').write_text('<base href="/play/arcana/">')
        with self.assertRaises(ValueError):
            transfer(self.root, '/arcana/', self.ftp)
        self.assertFalse(self.ftp.mock_calls)

    def test_no_symlinks_hardlinks_or_special_files(self):
        path = self.root / 'extra'
        for target in [self.root / 'assets', self.root / 'index.html', self.root / 'missing']:
            path.symlink_to(target)
            with self.assertRaises(ValueError):
                transfer(self.root, '/arcana/', self.ftp)
            path.unlink()
        os.link(self.root / 'index.html', path)
        with self.assertRaises(ValueError):
            transfer(self.root, '/arcana/', self.ftp)
        path.unlink()
        os.mkfifo(path)
        with self.assertRaises(ValueError):
            transfer(self.root, '/arcana/', self.ftp)
        alias = self.root.parent / 'alias'
        alias.symlink_to(self.root)
        with self.assertRaises(ValueError):
            transfer(alias, '/arcana/', self.ftp)
        self.assertFalse(self.ftp.mock_calls)

    def test_missing_base_and_redirected_directory_fail_closed(self):
        self.ftp.cwd.side_effect = ftplib.error_perm('550 missing')
        with self.assertRaises(ftplib.error_perm):
            transfer(self.root, '/arcana/', self.ftp)
        self.assertEqual(self.ftp.mock_calls, [call.cwd('/arcana/')])
        self.ftp.cwd.side_effect = None
        for replies in [['/'], ['/arcana', '/other/assets']]:
            self.ftp.pwd.side_effect = replies
            with self.assertRaises(ValueError):
                transfer(self.root, '/arcana/', self.ftp)
        self.ftp.mkd.assert_not_called()
        self.ftp.storbinary.assert_not_called()

    def test_failed_upload_stops_before_rename(self):
        self.ftp.storbinary.side_effect = ftplib.error_temp('426 interrupted')
        with self.assertRaises(ftplib.error_temp):
            transfer(self.root, '/arcana/', self.ftp)
        self.ftp.rename.assert_not_called()
        self.assertEqual(self.ftp.storbinary.call_count, 1)
