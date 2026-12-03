# Gameplay verification

Run from the project root with the project-local Godot executable, or point `MMO_GODOT_BIN` at a matching Godot editor executable.

    tests/run.sh acceptance
    tests/run.sh depth
    tests/run.sh content
    tests/run.sh balance --report=/absolute/path/balance.json
    tests/run.sh endings

The depth suite checks the current campaign rules through the public planning and settlement interfaces, including same-seed case branches, pledge accounting, refund processing, audience retention, launch scope, and both save versions. The acceptance, endings, and balance suites characterize the original rules for campaigns already in progress. The balance suite pairs four original-rules policies on the same 256 training and 64 held-out seeds per difficulty. Each seed assigns the same founder to all four policies. The runner treats script and engine errors as failures even if Godot exits zero.

The content suite runs the three-act schedule through multiple seeded campaigns, compares two replies to the same case, plays each challenge to closure, and checks separate career records and save compatibility. Its campaign policy checks cover playability and authored coverage. It reports no estimate of the time a person will spend playing.

For a smaller diagnostic run, use `tests/run.sh balance --split=training --difficulty=standard --count=8 --no-gates`. A one-campaign replay can specify `--seed=`, `--founder=`, `--strategy=`, and `--count=1`. Keep diagnostic runs separate from release evidence.

On Linux with a graphical session, use a fresh XDG data directory for the rendered keyboard and scale test.

    XDG_DATA_HOME="$(mktemp -d)" tests/run.sh accessibility

The test walks visible keyboard controls and checks focus and clipping at 1280×720 and 1920×1080, each at 100% and 150% scale. It uses Godot input events within its own window. It can narrow a diagnostic run with `--height=720 --scale=150 --page=roadmap`.
