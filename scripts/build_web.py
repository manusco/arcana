#!/usr/bin/env python3
"""Build Arcana for an explicit, allowlisted public origin and path."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
TARGETS = {
    'legacy': ('/', 'https://arcana.23moments.com/'),
    'studio': ('/play/arcana/', 'https://23moments.com/play/arcana/'),
}


def configure_release(output, target):
    base, url = TARGETS[target]
    index = output / 'index.html'
    html = index.read_text()
    if f'<base href="{base}">' not in html:
        raise ValueError(f'Flutter output must use base {base}')
    legacy_url = TARGETS['legacy'][1]
    canonical = f'<link rel="canonical" href="{legacy_url}">'
    if canonical not in html:
        raise ValueError('Missing canonical URL in Flutter output')
    html = html.replace(legacy_url, url)
    manifest_path = output / 'manifest.json'
    manifest = json.loads(manifest_path.read_text())
    icons = manifest.get('icons')
    if not isinstance(icons, list) or not icons:
        raise ValueError('Missing PWA icons')
    for icon in icons:
        source = icon.get('src', '')
        path = Path(source)
        if not source or path.is_absolute() or '..' in path.parts or ':' in source or not (output / path).is_file():
            raise ValueError(f'Missing or out-of-scope PWA icon: {source}')
    manifest.update(start_url=base, scope=base, id=base)
    required = ('flutter_bootstrap.js', 'main.dart.js', 'favicon.png', 'og-image.png')
    for name in required:
        if not (output / name).is_file():
            raise ValueError(f'Missing release entry: {name}')
    if '"useLocalCanvasKit":true' not in (output / 'flutter_bootstrap.js').read_text():
        raise ValueError('Flutter release must use local CanvasKit')
    bootstrap = '<script src="flutter_bootstrap.js" async></script>'
    if target == 'legacy' and bootstrap not in html:
        raise ValueError('Missing Flutter bootstrap entry')
    index.write_text(html)
    recovery = output / 'recovery'
    recovery.mkdir(exist_ok=True)
    recovery_html = html.replace(
        f'<link rel="canonical" href="{url}">',
        f'<link rel="canonical" href="{url}recovery/">\n'
        '  <meta name="robots" content="noindex, follow">',
    )
    if target == 'legacy':
        recovery_html = recovery_html.replace(
            bootstrap, (ROOT / 'scripts' / 'recovery_fallback.html').read_text()
        )
        shutil.copyfile(ROOT / 'scripts' / 'recovery_entry.js', recovery / 'entry.js')
        shutil.copyfile(ROOT / 'scripts' / 'retire_service_worker.js', output / 'flutter_service_worker.js')
    (recovery / 'index.html').write_text(recovery_html)
    manifest_path.write_text(json.dumps(manifest, indent=4) + '\n')
    shutil.copyfile(ROOT / 'web' / '.htaccess', output / '.htaccess')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('target', choices=TARGETS)
    parser.add_argument('--studio-accepted', action='store_true',
                        help='Enable the legacy link only after hosted Studio acceptance')
    args = parser.parse_args()
    if args.studio_accepted and args.target != 'legacy':
        parser.error('--studio-accepted applies only to legacy builds')
    flags = ['--dart-define=ARCANA_STUDIO_ACCEPTED=true'] if args.studio_accepted else []
    base, _ = TARGETS[args.target]
    output = ROOT / 'build' / f'web-{args.target}'
    subprocess.run(['flutter', 'build', 'web', '--release', *flags, '--base-href', base,
                    '--pwa-strategy=none', '--no-web-resources-cdn', '--output', str(output)], cwd=ROOT, check=True)
    configure_release(output, args.target)
    print(f'Validated local web release: {output}')


if __name__ == '__main__':
    main()
