#!/usr/bin/env python3
"""Exercise a failed Windows export while a verified archive set already exists."""
from contextlib import redirect_stdout
import io
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

import package_release


def main():
    with TemporaryDirectory(prefix='mmo package failure ') as path:
        root = Path(path)
        dist = root / 'dist'
        dist.mkdir()
        (root / 'docs/licenses').mkdir(parents=True)
        (root / 'docs/INSTALL.md').touch()
        (root / 'docs/DISTRIBUTION.md').touch()
        (root / 'docs/LICENSES.md').touch()
        (root / 'CHANGELOG.md').touch()
        (root / 'project.godot').write_text('config/version="1.0.0"\n')
        previous = {
            'mmo-scam-simulator-1.0.0-full-linux-x86_64.zip': b'prior full Linux archive',
            'mmo-scam-simulator-1.0.0-demo-linux-x86_64.zip': b'prior demo Linux archive',
            'SHA256SUMS.txt': b'prior checksums',
            'manifest.json': b'prior build manifest',
        }
        for name, data in previous.items():
            (dist / name).write_bytes(data)
        fake_godot = root / 'fake-godot'
        fake_godot.write_text('''#!/usr/bin/env python3
import sys
from pathlib import Path
if '--version' in sys.argv:
    print('4.7.2.stable.official.test')
elif '--export-release' in sys.argv:
    preset, output = sys.argv[-2:]
    if preset == 'Windows Full':
        sys.exit(42)
    binary = Path(output)
    binary.write_bytes(b'\\x7fELF successful fixture')
    binary.with_suffix('.pck').write_bytes(b'fixture pack')
''')
        fake_godot.chmod(0o755)
        with patch.object(package_release, 'ROOT', root), patch.object(package_release, 'DIST', dist), \
                patch('sys.argv', ['package_release.py', '--godot', str(fake_godot)]), redirect_stdout(io.StringIO()):
            try:
                package_release.main()
            except RuntimeError as failure:
                assert 'Windows Full export failed' in str(failure)
            else:
                raise AssertionError('Expected the deliberately failed export to abort packaging.')
        for name, data in previous.items():
            assert (dist / name).read_bytes() == data, name
        print('Package failure isolation: existing archives and manifests preserved')


if __name__ == '__main__':
    main()
