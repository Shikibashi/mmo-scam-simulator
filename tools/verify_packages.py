#!/usr/bin/env python3
"""Verify archive bytes, exported resource separation, and offline Linux launch."""
from pathlib import Path
import json
import os
import struct
import subprocess
import tempfile
import zipfile

from package_release import DIST, ROOT, digest, source_id

GODOT = ROOT / '.tooling/godot'
OFFLINE = ['unshare', '--user', '--map-root-user', '--net']
LOGS = DIST / 'verification'


def verify_binary(path, platform):
    with path.open('rb') as stream:
        header = stream.read(64)
        if platform == 'linux':
            assert header[:6] == b'\x7fELF\x02\x01' and header[18:20] == b'\x3e\x00', path
        else:
            assert header[:2] == b'MZ', path
            stream.seek(struct.unpack_from('<I', header, 60)[0])
            assert stream.read(6) == b'PE\x00\x00\x64\x86', path


def run(label, args, directory, environment):
    result = subprocess.run(OFFLINE + list(map(str, args)), cwd=directory, env=environment, text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=45)
    log = LOGS / f'{label}.log'
    log.write_text(result.stdout)
    if result.returncode or any(failure in result.stdout for failure in ('ERROR:', 'FAIL:', 'were leaked at exit')):
        raise RuntimeError(f'{label} failed with exit {result.returncode}. See {log}.')
    print(f'{label}: passed', flush=True)


def main():
    LOGS.mkdir(exist_ok=True)
    manifest = json.loads((DIST / 'manifest.json').read_text())
    assert {(row['os'], row['edition']) for row in manifest} == {
        (platform, edition) for platform in ('linux', 'windows') for edition in ('full', 'demo')
    } and len(manifest) == 4
    assert {row['source_sha256'] for row in manifest} == {source_id()}, 'Runtime source changed after export.'
    with tempfile.TemporaryDirectory(prefix='Fresh package path ', dir=ROOT / '.tooling') as work:
        directory = Path(work)
        for row in manifest:
            archive_path = DIST / row['archive']
            assert digest(archive_path) == row['archive_sha256']
            with zipfile.ZipFile(archive_path) as archive:
                assert archive.testzip() is None
            subprocess.run(['unzip', '-q', archive_path, '-d', directory], check=True)
            folder = directory / archive_path.stem
            actual = json.loads((folder / 'build.json').read_text())
            assert actual == {key: row[key] for key in actual}
            binary = folder / row['binary']
            pack = folder / row['data']
            verify_binary(binary, row['os'])
            assert digest(binary) == row['binary_sha256'] and digest(pack) == row['data_sha256']
            assert (folder / 'INSTALL.md').is_file() and (folder / 'RELEASE-NOTES.md').is_file()
            assert (folder / 'DISTRIBUTION.md').is_file()
            assert (folder / 'licenses/Godot-LICENSE.txt').is_file()
            assert len(list((folder / 'licenses/assets/fonts').glob('*-OFL.txt'))) == 3
            label = row['os'] + '-' + row['edition']
            clean_profile = directory / (label + '-profile')
            env = os.environ | {'XDG_DATA_HOME': str(clean_profile), 'XDG_CONFIG_HOME': str(directory / 'config')}
            run(f'{label}-pack', [GODOT, '--headless', '--main-pack', pack, '--script', ROOT / 'tools/inspect_pack.gd', '--', row['edition']], folder, env)
            if row['os'] == 'windows':
                continue
            assert os.access(binary, os.X_OK), 'Linux distribution lost the executable mode.'
            size = '1280x720' if row['edition'] == 'full' else '1920x1080'
            graphics = ['--display-driver', 'x11', '--audio-driver', 'Dummy', '--resolution', size]
            run(f'{label}-launch', [binary, *graphics, '--quit-after', '20'], folder, env)
            run(f'{label}-play-save', [GODOT, *graphics, '--main-pack', pack, '--script', ROOT / 'tools/verify_ui.gd'], folder, env)
            save = clean_profile / 'MMO Scam Simulator' / row['edition'] / 'autosave.a'
            assert save.is_file(), 'Exported pack did not persist the campaign.'
            run(f'{label}-restart', [binary, *graphics, '--quit-after', '20'], folder, env)
    print('Four archive checksums and PCKs verified. Both Linux release executables launched and restarted offline.')


if __name__ == '__main__':
    main()
