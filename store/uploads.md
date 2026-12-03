# Steam upload files

## Graphics

| File in `graphics/` | Size | Steamworks field |
| --- | --- | --- |
| `store-header.png` | 920 × 430 | Store header capsule |
| `store-small.png` | 462 × 174 | Small capsule |
| `store-main.png` | 1232 × 706 | Main capsule |
| `store-vertical.png` | 748 × 896 | Vertical capsule |
| `library-capsule.png` | 600 × 900 | Library capsule |
| `library-header.png` | 920 × 430 | Library header |
| `library-hero.png` | 3840 × 1240 | Library hero |
| `library-logo.png` | 1280 pixels wide, transparent | Library logo |
| `shortcut-icon.png` | 512 × 512 | Shortcut icon |
| `app-icon.jpg` | 184 × 184 | App icon |

The capsule composition uses the same original desk illustration and logotype as the game. The generator uses the title-only wordmark and text-free illustration variants. Preview the uploaded graphics in Steamworks at the displayed sizes, including its 120 × 45 crop of the small capsule. [Store capsules](https://partner.steamgames.com/doc/store/assets/standard) · [Library graphics](https://partner.steamgames.com/doc/store/assets/libraryassets) · [Community and client icons](https://partner.steamgames.com/doc/store/assets/community)

## Achievements

The game and store metadata share stable IDs from [the game catalog](../content/achievements.json). The `achievements/` directory contains definitions, English localization, and a pair of 256 × 256 PNGs for each achievement. The full game's App ID owns these achievements. Leave the Steam feature unlisted until the runtime connection and game unlocks have been tested for that App ID. If the publisher imports the CSVs, confirm their pending changes in the Steamworks bulk editor before saving. [Steamworks achievement upload format](https://partner.steamgames.com/doc/features/achievements/ach_guide)

## Reproduction

Run `python3 store/export_achievements.py` and `python3 store/export_graphics.py` with Python and Pillow. These tools prepare the publisher uploads. Gameplay runs independently through the packaged Godot executable. Game artwork and fonts are inventoried with the release assets. The icon shapes and capsule compositions are original project artwork.

Run `python3 store/verify_store.py --require-screenshots` to check the finished publisher assets and capture dimensions. Inspect the actual screenshots for gameplay and legibility before release.
