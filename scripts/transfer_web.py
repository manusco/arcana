"""Plan both Arcana releases offline. Upload legacy only. Never discover a remote base."""
import argparse
import ftplib
from html.parser import HTMLParser
import json
import os
from pathlib import Path
import re
import secrets
import ssl
import stat

LEGACY_BASE = '/arcana/'
SAFE_NAME = re.compile(r'[A-Za-z0-9_][A-Za-z0-9_-]*(?:\.[A-Za-z0-9_-]+)*')


class BaseTags(HTMLParser):
    def __init__(self):
        super().__init__()
        self.tags = []

    def handle_starttag(self, tag, attrs):
        if tag == 'base':
            self.tags.append(attrs)


def verify_marker(path, expected):
    parser = BaseTags()
    parser.feed(path.read_text(encoding='utf-8'))
    parser.close()
    if parser.tags != [[('href', expected)]]:
        raise ValueError(f'Expected exactly one Flutter base {expected}')


def plan(root, base, *, studio=False):
    if studio:
        if (not base.startswith('/') or not base.endswith('/') or
                base.startswith(LEGACY_BASE) or
                not all(SAFE_NAME.fullmatch(part) for part in base[1:-1].split('/'))):
            raise ValueError('Expected an explicit separate non-root directory with trailing slash')
    elif base != LEGACY_BASE:
        raise ValueError('Expected the existing legacy FTP base /arcana/')
    if ('..' in root.parts or any(p.is_symlink() for p in root.parents) or
            not stat.S_ISDIR(root.lstat().st_mode)):
        raise ValueError('Expected a real release directory')
    directories = {}

    def visit(directory):
        relative = directory.relative_to(root)
        remote = base if directory == root else base + relative.as_posix()
        files = directories[remote] = []
        for path in sorted(directory.iterdir()):
            info = path.lstat()
            regular = stat.S_ISREG(info.st_mode) and info.st_nlink == 1
            if directory == root and regular and path.name == '.last_build_id':
                continue
            if not SAFE_NAME.fullmatch(path.name) and not (
                    directory == root and regular and path.name == '.htaccess'):
                raise ValueError('Unexpected release filename')
            if stat.S_ISDIR(info.st_mode):
                visit(path)
            elif regular:
                files.append(path)
            else:
                raise ValueError('Links and special files are forbidden')

    visit(root)
    required = {'index.html', 'flutter_bootstrap.js', 'main.dart.js'}
    if not required.issubset(path.name for path in directories[base]):
        raise ValueError('Incomplete Flutter release')
    expected = '/play/arcana/' if studio else '/'
    verify_marker(root / 'index.html', expected)
    if studio:
        if not {'manifest.json', '.htaccess'}.issubset(path.name for path in directories[base]):
            raise ValueError('Missing Studio release metadata')
        verify_marker(root / 'recovery/index.html', expected)
        manifest = json.loads((root / 'manifest.json').read_text(encoding='utf-8'))
        if any(manifest.get(key) != expected for key in ('id', 'start_url', 'scope')):
            raise ValueError('Incorrect Studio manifest base')
    directories[base].sort(key=lambda path: path.name == 'index.html')
    return directories


def verify_directory(ftp, directory):
    expected = directory.rstrip('/')
    if ftp.pwd() not in (expected, expected + '/'):
        raise ValueError('FTP working directory differs from the requested path')


def listing(ftp, directory):
    if not directory.startswith(LEGACY_BASE) or (
            directory != LEGACY_BASE and
            not all(SAFE_NAME.fullmatch(part) for part in directory[len(LEGACY_BASE):].split('/'))):
        raise ValueError('Unsafe FTP directory')
    ftp.cwd(directory)
    verify_directory(ftp, directory)

    # MLSD can report a symlink as its target type. Require independent Unix
    # metadata, including hidden files, before entering any child directory.
    entries = {}

    def record(line):
        fields = line.split(None, 8)
        if len(fields) != 9 or not re.fullmatch(r'[-d][rwxstST-]{9}', fields[0]):
            raise ValueError('Remote link, special file or unsupported Unix listing')
        name = fields[8]
        if name in entries:
            raise ValueError('Duplicate remote entry')
        if name not in ('.', '..'):
            entries[name] = 'dir' if fields[0][0] == 'd' else 'file'

    ftp.retrlines('LIST -a', record)
    machine = {}
    for name, facts in ftp.mlsd():
        kind = facts.get('type', '').lower()
        if (name, kind) in (('.', 'cdir'), ('..', 'pdir')):
            continue
        if name in machine or kind not in ('file', 'dir'):
            raise ValueError('Ambiguous MLSD entry')
        machine[name] = kind
    if entries != machine:
        raise ValueError('Remote directory listings disagree')
    return entries


def parent_and_name(directory):
    parent, name = directory.rsplit('/', 1)
    return (LEGACY_BASE if parent == LEGACY_BASE.rstrip('/') else parent), name


def checked_listing(ftp, directory):
    # Recheck each ancestor from the verified base. A child can become a link
    # after preflight or while the temporary file is being uploaded.
    if directory != LEGACY_BASE:
        parent, name = parent_and_name(directory)
        if checked_listing(ftp, parent).get(name) != 'dir':
            raise ValueError('Remote directory changed')
    return listing(ftp, directory)


def upload(ftp, directories):
    # Preflight existing parents and leaves before issuing even one MKD.
    observed = {}
    for directory, files in directories.items():
        if directory != LEGACY_BASE:
            parent, name = parent_and_name(directory)
            kind = observed[parent].get(name)
            if kind is None:
                observed[directory] = {}
                continue
            if kind != 'dir':
                raise ValueError('Expected a remote directory')
        entries = observed[directory] = listing(ftp, directory)
        if any(entries.get(path.name, 'file') != 'file' for path in files):
            raise ValueError('Expected a regular remote file')

    for directory in directories:
        if directory == LEGACY_BASE:
            continue
        parent, name = parent_and_name(directory)
        if name not in observed[parent]:
            if name in checked_listing(ftp, parent):
                raise ValueError('Destination changed during the transfer')
            ftp.mkd(directory)
            if checked_listing(ftp, directory):
                raise ValueError('New remote directory is not empty')

    # Send assets first and publish the root index last. Never delete on error.
    for directory, files in reversed(directories.items()):
        prefix = directory.rstrip('/') + '/'
        for path in files:
            entries = checked_listing(ftp, directory)
            temporary = '.arcana-upload-' + secrets.token_hex(16)
            if temporary in entries or entries.get(path.name, 'file') != 'file':
                raise ValueError('Unsafe remote upload target')
            with path.open('rb') as stream:
                verify_directory(ftp, directory)
                ftp.storbinary('STOR ' + prefix + temporary, stream)
            verify_directory(ftp, directory)
            entries = checked_listing(ftp, directory)
            if entries.get(temporary) != 'file' or entries.get(path.name, 'file') != 'file':
                raise ValueError('Unsafe remote rename')
            verify_directory(ftp, directory)
            ftp.rename(prefix + temporary, prefix + path.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('--base', required=True)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument('--upload', action='store_true')
    mode.add_argument('--studio-plan', action='store_true', help='Offline only, no FTP access')
    args = parser.parse_args()
    directories = plan(args.root, args.base, studio=args.studio_plan)
    target = 'studio' if args.studio_plan else 'legacy'
    print(f'Validated {sum(map(len, directories.values()))} {target} files under {args.base}')
    if not args.upload:
        return
    host, user, password = (os.environ[key] for key in ('FTP_SERVER', 'FTP_USERNAME', 'FTP_PASSWORD'))
    if not re.fullmatch(r'[A-Za-z0-9.-]+', host) or not user or not password:
        raise ValueError('Expected an FTP hostname and nonempty credentials')
    with ftplib.FTP_TLS(context=ssl.create_default_context(), timeout=45) as ftp:
        ftp.connect(host)
        ftp.login(user, password)
        ftp.prot_p()
        upload(ftp, directories)


if __name__ == '__main__':
    main()
