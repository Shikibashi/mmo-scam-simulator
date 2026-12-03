# Build and distribute

Build from Linux x86-64 with Bash, Python 3, `curl`, `unzip`, `sha256sum`, and the project-local Godot tools. Run the checks in the source README before creating a candidate:

```bash
./tools/bootstrap_godot.sh
./tools/package_release.py
cd dist
sha256sum -c SHA256SUMS.txt
```

`manifest.json` records each ZIP's edition, architecture, archive checksum, output-file checksums, and source fingerprint. Each ZIP is independently installable. Preserve the executable, matching PCK, installation information, build manifest, and license notices when creating depots or mirroring the build. The full game and demo can share a version number, but each must use its own archive and storefront app configuration.

To repeat Linux checks, run `tools/verify_packages.py` from the source checkout with a working X11 display and Linux user/network namespaces. The verifier checks all archives, uses Godot to inspect the four exported resource packs, and tests Linux launch, campaign play, local saves, and restart from fresh paths while offline. It records logs in `dist/verification/`. Windows packages require an additional native install-and-play check.

`tools/capture_store.sh /absolute/path/to/the/full/linux/executable` records the five store screenshot scenarios from the packaged game at 1920 × 1080. It needs X11 with a screen that can accommodate that window. `store/` contains the description, capsules, achievement definitions, trailer storyboard, capture briefs, and publisher checklist.

For Steam, configure separate full-game and associated demo App IDs, platform depots and launch paths, and test fresh installation from an account with access to each application. Register achievement definitions, localization, and icons using the matching full-game App ID. Verify achievement integration on that account before advertising Steam Achievements. Submit the applicable survey and actual store/runtime assets for review. [Steam demo configuration](https://partner.steamgames.com/doc/store/application/demos) · [Steam achievements](https://partner.steamgames.com/doc/features/achievements/ach_guide) · [Steam release process](https://partner.steamgames.com/doc/store/releasing)
