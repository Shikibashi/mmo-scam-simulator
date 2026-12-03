# MMO Scam Simulator

Run an independent MMORPG studio and keep its monthly commitments, its payroll, and its audience in the same room. The game is single-player and plays locally on desktop.

## Run from source

On Linux x86-64, run `./tools/bootstrap_godot.sh` once to download and verify the pinned Godot editor and release templates into `.tooling/`. Launch the project using `.tooling/godot --path .`. For an editor session, add `--editor`. Development mode can start the demo with `-- --demo`.

```bash
.tooling/godot --headless --path . --script tools/verify_saves.gd
tests/run.sh acceptance
tests/run.sh endings
tests/run.sh depth
tests/run.sh content
tests/run.sh balance --report="$PWD/tests/balance-results.json"
./tools/package_release.py
```

The simulation under `simulation/` owns monthly decisions and outcome state. `content/` holds the authored world, crises and achievement definitions. `ui/` presents the same simulation used by tests. `services/local_store.gd` owns local persistence and settings.

To try the deeper studio rules, run the project from source and choose **Open a studio → Board Review**. It puts two inherited commitments, a competing studio and a short runway into a 12-month campaign. New full campaigns and the six-month demo also use the new rules. Existing campaigns resume under their original rules. [Guide to the new decisions](docs/DEPTH.md)

The full **Founding campaign** now has three acts with linked case files. **Launch Weekend**, **Independent Audit**, and **The Retention Bet** are separate 12-month challenges with different opening conditions and objective reports. The source project contains this content. The archived downloads still reflect their published version. [Campaign and challenge guide](docs/CAMPAIGN-CONTENT.md)

The `dist/` directory receives four archives and a checksum manifest. See [installation](docs/INSTALL.md), [distribution](docs/DISTRIBUTION.md), [acceptance and backlog](docs/ACCEPTANCE.md), [asset and engine notices](docs/LICENSES.md), and [store materials](store/).
