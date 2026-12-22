"""Plan or upload a prebuilt Arcana legacy release. Never discover a remote base."""
import argparse
import ftplib
import os
from pathlib import Path
import re
import secrets
import ssl
import stat

LEGACY_BASE = '/arcana/'
SAFE_NAME = re.compile(r'[A-Za-z0-9_][A-Za-z0-9_-]*(?:\.[A-Za-z0-9_-]+)*')


def plan(root, base):
    if base != LEGACY_BASE:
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
    if '<base href="/">' not in (root / 'index.html').read_text(encoding='utf-8'):
        raise ValueError('Expected the legacy Flutter target')
    directories[base].sort(key=lambda path: path.name == 'index.html')
    return directories


def enter(ftp, directory, *, create=False):
    try:
        ftp.cwd(directory)
    except ftplib.error_perm as error:
        if not create or not str(error).startswith('550 '):
            raise
        ftp.mkd(directory)
        ftp.cwd(directory)
    expected = directory.rstrip('/')
    if ftp.pwd() not in (expected, expected + '/'):
        raise ValueError('FTP working directory differs from the requested path')


def upload(ftp, directories):
    # Preorder validates every parent before its children. The base must exist.
    for directory in directories:
        enter(ftp, directory, create=directory != LEGACY_BASE)
    # Send assets first and publish the root index last. Never delete on error.
    for directory, files in reversed(directories.items()):
        enter(ftp, directory)
        prefix = directory.rstrip('/') + '/'
        for path in files:
            temporary = prefix + '.arcana-upload-' + secrets.token_hex(16)
            with path.open('rb') as stream:
                ftp.storbinary('STOR ' + temporary, stream)
            ftp.rename(temporary, prefix + path.name)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('root', type=Path)
    parser.add_argument('--base', required=True)
    parser.add_argument('--upload', action='store_true')
    args = parser.parse_args()
    directories = plan(args.root, args.base)
    print(f'Validated {sum(map(len, directories.values()))} legacy files under {args.base}')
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
