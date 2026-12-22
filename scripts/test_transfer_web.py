import ftplib
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import ANY, Mock, call, patch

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

        self.remote = {'/arcana/': {}}

        def mkdir(directory):
            self.remote['/arcana/']['assets'] = 'dir'
            self.remote[directory] = {}

        def store(command, _stream):
            self.remote[self.ftp.pwd.return_value][Path(command).name] = 'file'

        def rename(source, destination):
            entries = self.remote[self.ftp.pwd.return_value]
            entries[Path(destination).name] = entries.pop(Path(source).name)

        def listing(command, receive):
            for name, kind in self.remote[self.ftp.pwd.return_value].items():
                mode = {'dir': 'd', 'file': '-', 'link': 'l'}[kind]
                receive(f'{mode}rwxrwxrwx 1 owner group 10 Dec 22 12:00 {name}')

        self.ftp.retrlines.side_effect = listing
        self.ftp.mlsd.side_effect = lambda: [
            (name, {'type': kind}) for name, kind in self.remote[self.ftp.pwd.return_value].items()]
        self.ftp.mkd.side_effect = mkdir
        self.ftp.storbinary.side_effect = store
        self.ftp.rename.side_effect = rename

    def test_parent_replaced_after_store_blocks_rename(self):
        store = self.ftp.storbinary.side_effect

        def replace_parent(command, stream):
            store(command, stream)
            self.remote['/arcana/']['assets'] = 'link'

        self.ftp.storbinary.side_effect = replace_parent
        with self.assertRaisesRegex(ValueError, 'Remote link'):
            transfer(self.root, '/arcana/', self.ftp)
        self.ftp.rename.assert_not_called()

    def test_disappearing_staged_file_blocks_rename(self):
        self.ftp.storbinary.side_effect = None
        with self.assertRaises(ValueError):
            transfer(self.root, '/arcana/', self.ftp)
        self.ftp.rename.assert_not_called()


    def test_reject_remote_links_and_ambiguous_listings(self):
        self.ftp.mlsd.side_effect = None
        for line in ['lrwxrwxrwx 1 owner group 10 Dec 22 12:00 assets -> ../sibling',
                     'lrwxrwxrwx 1 owner group 10 Dec 22 12:00 index.html -> ../other',
                     'drwxrwxrwx 1 owner group 10 Dec 22 12:00 unexpected',
                     'unsupported format', '']:
            with self.subTest(line=line):
                self.ftp.mlsd.return_value = [('assets', {'type': 'dir'})]
                self.ftp.retrlines.side_effect = lambda cmd, receive: receive(line)
                with self.assertRaises(ValueError):
                    transfer(self.root, '/arcana/', self.ftp)
                self.ftp.retrlines.assert_called_with('LIST -a', ANY)
                self.ftp.cwd.assert_called_once_with('/arcana/')
                self.ftp.mkd.assert_not_called()
                self.ftp.storbinary.assert_not_called()
                self.ftp.reset_mock()

    def test_studio_offline_only(self):
        base = '/fixture/app/'
        with self.assertRaises(ValueError):
            plan(self.root, base, studio=True)
        marker = '<base href="/play/arcana/">'
        (self.root / 'index.html').write_text(marker)
        (self.root / 'recovery').mkdir()
        (self.root / 'recovery/index.html').write_text(marker)
        (self.root / 'manifest.json').write_text(
            '{"scope":"/play/arcana/","id":"/play/arcana/","start_url":"/play/arcana/"}')
        self.assertIn(base + 'assets', plan(self.root, base, studio=True))
        for bad in ['', '/', '/arcana/', '/arcana/app/', '/app', '/a//b/', '/../', '/a%2fb/']:
            with self.assertRaises(ValueError):
                plan(self.root, bad, studio=True)
        (self.root / 'index.html').write_text('<base href="/">' + marker)
        with self.assertRaises(ValueError):
            plan(self.root, base, studio=True)
        with self.assertRaises(ValueError):
            plan(self.root, '/arcana/')
        from transfer_web import main
        with patch('sys.argv', ['transfer_web', str(self.root), '--base', base,
                                '--studio-plan', '--upload']), patch('ftplib.FTP_TLS') as ftp:
            with self.assertRaises(SystemExit), patch('sys.stderr'):
                main()
            ftp.assert_not_called()

    def test_existing_base_only_and_atomic_per_file_uploads(self):
        transfer(self.root, '/arcana/', self.ftp)
        self.assertEqual(self.ftp.mock_calls[:2], [call.cwd('/arcana/'), call.pwd()])
        self.ftp.mkd.assert_called_once_with('/arcana/assets')
        renamed = []
        for method, args, _ in self.ftp.mock_calls:
            self.assertIn(method, {'cwd', 'pwd', 'mkd', 'storbinary', 'rename', 'retrlines', 'mlsd'})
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
        self.ftp.mlsd.side_effect = None
        self.ftp.mlsd.return_value = [('assets', {'type': 'dir'})]
        self.ftp.retrlines.side_effect = lambda cmd, receive: receive(
            'drwxrwxrwx 1 owner group 10 Dec 22 12:00 assets')
        for replies in [['/'], ['/arcana', '/other/assets']]:
            self.ftp.pwd.side_effect = replies
            with self.assertRaises(ValueError):
                transfer(self.root, '/arcana/', self.ftp)
        self.ftp.mkd.assert_not_called()
        self.ftp.storbinary.assert_not_called()

    @patch('transfer_web.secrets.token_hex', return_value='abc')
    def test_temp_collision_aborts_before_upload(self, _token):
        def contents():
            if self.ftp.pwd.return_value == '/arcana/':
                return 'assets', 'dir', 'drwxrwxrwx'
            return '.arcana-upload-abc', 'file', '-rw-rw-rw-'

        def listing(command, receive):
            name, _, mode = contents()
            receive(f'{mode} 1 owner group 10 Dec 22 12:00 {name}')

        self.ftp.retrlines.side_effect = listing
        self.ftp.mlsd.side_effect = lambda: [(contents()[0], {'type': contents()[1]})]
        with self.assertRaisesRegex(ValueError, 'Unsafe remote upload target'):
            transfer(self.root, '/arcana/', self.ftp)
        self.ftp.storbinary.assert_not_called()
        self.ftp.mkd.assert_not_called()

    def test_wrong_directory_after_upload_stops_before_rename(self):
        def redirect(*args):
            self.ftp.pwd.return_value = '/other'
        self.ftp.storbinary.side_effect = redirect
        with self.assertRaisesRegex(ValueError, 'working directory'):
            transfer(self.root, '/arcana/', self.ftp)
        self.ftp.storbinary.assert_called_once()
        self.ftp.rename.assert_not_called()

    def test_failed_upload_stops_before_rename(self):
        self.ftp.storbinary.side_effect = ftplib.error_temp('426 interrupted')
        with self.assertRaises(ftplib.error_temp):
            transfer(self.root, '/arcana/', self.ftp)
        self.ftp.rename.assert_not_called()
        self.assertEqual(self.ftp.storbinary.call_count, 1)
