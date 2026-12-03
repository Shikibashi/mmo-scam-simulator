# Asset provenance

The game artwork and audio in this directory were created for MMO Scam Simulator. The illustrations depict fictional people and objects. The audio contains synthesized tones composed and recorded for the game. The generators use no external image, music, or sound samples.

- `brand/` contains the wordmark, application icon, and founding-office illustration. Its editable source is `sources/draw_brand.py`. The clean desk and store wordmark variants omit in-world type and the game descriptor, respectively, for vendor asset use.
- `portraits/` contains original dossier illustrations for the eight creators, three founders, and eight employees. Its editable source is `sources/draw_portraits.py`.
- `audio/` contains four interface cues and **After Hours at the Founding Office**, a 48-second loop written and synthesized in `sources/compose_audio.py`.
- Barlow Condensed ExtraBold, Source Sans 3, and JetBrains Mono Regular are distributed as unmodified font binaries under the SIL Open Font License 1.1. See the individual license files in `fonts/`. Barlow and Source Sans 3 came from the [Google Fonts distribution](https://github.com/google/fonts/tree/main/ofl), with the upstream copyright notices. JetBrains Mono came from the local Fedora font package, with the [upstream license](https://github.com/JetBrains/JetBrainsMono/blob/master/OFL.txt).

The asset generators run from any working directory and write only to the corresponding asset subdirectories. Pillow is needed to regenerate the brand and portraits. FFmpeg with libvorbis is needed to encode the score. The game uses the resulting PNG, WAV, and Ogg files directly.
