# Release candidate acceptance

Game version 1.0.1 uses Godot 4.7.2-stable official. The package [manifest](../dist/manifest.json) identifies the runtime source fingerprint and the four artifact hashes. Treat this as a release candidate until the external gates below have evidence.

## Development backlog

- [x] Implement the monthly decision loop, open studio flow, separate demo and closing reports.
- [x] Connect development and staff to crowdfunding commitments, audience response, cash settlement, market competition, refunds and legal pressure.
- [x] Add three founders, three difficulties, seeded starts, scenarios, modifiers, ending collection and local achievements.
- [x] Implement save generations, autosave, manual slots, isolated demo data, settings and recovery.
- [x] Author 24 crisis families, in-world voices, story references, portraits, sound and a music loop. Six crisis families ship in the demo pack.
- [x] Verify headless campaigns and endings, and exercise rendered navigation and scaling.
- [x] Export four portable archives and prepare the store copy, art, achievement definitions, release notes and trailer storyboard.
- [ ] Complete native Windows QA and representative modest-hardware graphical testing.
- [ ] Complete unfamiliar-player sessions, resolve findings and record exploratory purchase interest.
- [ ] Verify publisher-dependent review, disclosure, depot and optional Steam achievement integration steps.

## Automated acceptance

- **PASS** `tests/run.sh acceptance` completed 11,476 checks. Coverage includes deterministic replay, budget conservation, rejection of invalid or duplicate charges, warnings, narrative references and demo limits. `tests/run.sh endings` reached seven of seven outcomes through ordinary decisions. Its perpetual-alpha fixture opened paid early access and survived to month 36 with incomplete core work.
- **PASS** `tests/run.sh balance --report=tests/balance-results.json` completed 3,072 training and 768 holdout campaigns across three difficulties. On the Standard holdout, development-first released sustainably in 64/64 campaigns and promotion-first survived after opening paid alpha in 64/64. Mean closing cash was $835,826 and $974,177 respectively. Mean credibility was 100 and 89.6. The four policy scripts produced stable terminal outcomes across the chosen seeds, while targeted policies exercised the other endings. See the [fingerprinted policy report](../tests/balance-results.json) for coverage and limits.
- **PASS** `tools/verify_saves.gd` recovered a prior generation after corrupt data, preserved newer and independent saves, blocked cross-edition loading, handled unwritable storage, round-tripped settings and kept career counts correct across replays. Its unwritable-storage injection produces one expected filesystem error. `python3 tools/verify_package_atomic.py` confirmed a simulated Windows export failure preserves existing archives and manifests.
- **PASS** `tests/run.sh accessibility` exercised 780 keyboard focus stops on Linux X11 with Mesa llvmpipe. It checked 1280×720 and 1920×1080 at 100% and 150%, including visible focus, reverse traversal and scrolling to controls. Automated rendering exercised navigation and scale. It did not measure assistive-technology compatibility or audio audibility.
- **PASS** Headless settlement measured 0.407 ms p95 over 144 turns with a four-logical-CPU affinity and 8 GiB virtual-memory ceiling on the Intel i9-10900K host. Peak process RSS was approximately 114 MiB for this headless check. The restriction supports a local computation check. Representative low-end system performance still needs native graphical measurement.

## Release verification

- **PASS** The 1.0.1 readability regression confirmed the old build rendered body, button and dropdown text at weight 200. The updated theme applies weight 500 to body text and 600 to controls. The rendered suite verified 780 keyboard stops at 720p and 1080p with 100% and 150% UI scaling. The Linux full and demo exports passed offline launch, campaign play through their exported resources, save, and restart checks. The five gameplay images were recaptured from the new full Linux executable. [Before](../dist/verification/readability/dossier-before.png) · [After](../dist/verification/readability/dossier-after.png) · [Package checks](../dist/verification/readability/package-check.log)
- **PASS** `tools/verify_packages.py` matched the source fingerprint, archive hashes, x86-64 headers, notices, and full/demo resource boundaries. Fresh extraction used a path containing spaces. Both Linux release executables launched and restarted inside an isolated network namespace. The rendered package-resource tests completed 36 full-game months and six demo months, then independently read autosave and manual saves and restored the closing reports. The Windows ZIPs and PCKs passed integrity and pack-content checks. Windows executable runtime remains unverified. See the [verification logs](../dist/verification/).
- **PASS** `tools/capture_store.sh` recorded five 1920×1080 gameplay images from the final packaged Linux executable. `python3 store/verify_store.py --require-screenshots` verified the images, two product descriptions, 10 store graphics, 20 achievement definitions, and 40 icons. See the [store materials](../store/).

See [distribution instructions](DISTRIBUTION.md) and the [commercial launch checklist](../store/launch-checklist.md). Native Windows QA, publisher access, optional signing, Steam runtime achievement integration and submission are distinct checks. The price is a planning target. Automated play establishes functional progression and balance under the tested policies. Purchase intent and commercial readiness require unfamiliar-player and publisher evidence.
