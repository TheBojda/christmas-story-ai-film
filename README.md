# A Christmas Story — an AI film built with Markdown and Bash

The source materials and assembly scripts for **Simulated Reality — A Christmas Story**, a sci-fi film by Laszlo Fazekas, adapted from the opening short story in his book *Simulated Reality*.

## Watch the film · Get the free book

**[Watch A Christmas Story on YouTube](https://www.youtube.com/watch?v=553P0FnphWg)** — see the finished film before exploring how it was made.

**[Get Simulated Reality for free](https://simulatedrealitybook.com/)** — read the book that contains the original story and explore more of its ideas about consciousness and reality.

On Christmas Eve in Central Park, a troubled man meets a stranger on a park bench. Their conversation opens up questions about identity, consciousness, and the nature of reality.

If the film sparks your curiosity, continue with the free book. Sharing the film and the book’s website also helps others discover the story.

## Behind the scenes

The project began with a goal: turn a short story into a film with a budget below $100. Its approach is to treat filmmaking like a software project: keep the storyboard, prompts, references, and assembly instructions in version control, then build the finished film with scripts.

## The approach

The film combines a narrated introduction, 50 generated dialogue shots, and a narrated ending with credits. The introduction and ending use still images; the central conversation uses Seedance 2.5 footage.

Consistency across independently generated clips was the main production challenge. Chaining the last frame of one clip into the next did not work reliably enough. The workflow that worked was:

1. Prepare reusable character sheets, voice samples, location images, and camera references.
2. Break the story into short shots, each containing a single continuous camera recording.
3. Reuse the same references across shots and change camera angles at cuts.
4. Generate each shot separately in Seedance using the instructions in the storyboard.
5. Remove unwanted generated background music with Eluate.
6. Assemble the clips and mix a continuous background score with FFmpeg.

ChatGPT helped prepare the shot breakdown, prompts, and scripts. The dialogue score was generated separately with ElevenLabs in two parts, then joined with a crossfade during assembly.

## Repository contents

| Path | Contents |
| --- | --- |
| [storyboard.md](storyboard.md) | Shot-by-shot prompts, reference links, expected video paths, durations, and generation settings. |
| [assets/characters/](assets/characters/) | Character images and voice references. |
| [assets/locations/](assets/locations/) | Location reference imagery. |
| [assets/cameras/](assets/cameras/) | Framing and composition references for the conversation. |
| [assets/intro/](assets/intro/) | Opening title artwork. |
| [assets/first_part/](assets/first_part/) | Opening narration text, image prompts, and stills. |
| [assets/last_part/](assets/last_part/) | Ending narration text, image prompts, stills, and credits artwork. |
| [scripts/](scripts/) | Film assembly, opening and ending rendering, audio cleanup, and text overlay utilities. |

The storyboard is a production document, not an API client. The scripts do not call Seedance or ElevenLabs, generate footage, or interpret the prompt settings. The assembly script reads the `![video](...)` entries in storyboard order.

## Requirements

For video assembly, use a Linux environment with:

- Bash, including `mapfile` support.
- FFmpeg and ffprobe, with the `libx264` encoder and AAC support.
- Standard command-line utilities, including GNU `realpath`, `sed`, `awk`, and `mktemp`.
- Enough temporary disk space for normalized copies of all clips and the merged film.

Optional tools:

- **Eluate** for removing generated background music. The wrapper expects its executable at `$HOME/eluate-env/bin/eluate`; edit `scripts/eluate.sh` if your installation differs.
- **Python 3 and Pillow** for adding narration text to still images. The default font is `/usr/share/fonts/truetype/dejavu/DejaVuSerif.ttf`; use `--font` to select another font.
- Access to **Seedance** to generate shots and a way to create the narration and score.

## Prepare the media

The supplied references, text, and scripts document the production, but the current source tree does **not** contain all media needed to render the film. Supply these files before building:

| Files | Purpose |
| --- | --- |
| `assets/scene1.mp4` through `assets/scene50.mp4` | Generated conversation shots, with audio, following the storyboard. |
| `assets/bg_music/part1.mp3`, `assets/bg_music/part2.mp3` | The two parts of the conversation score. |
| `assets/intro/grand_project-carol-of-the-bells_59sec-263250.mp3` | Music input referenced by the opening and, by default, the ending script. |
| `assets/first_part/output-1796478245037.mp3` | Opening narration. |
| `assets/last_part/lp_01a.mp3`, `lp_01b.mp3`, `lp_02a.mp3`, `lp_02b.mp3`, `lp_02c.mp3` | Ending narration segments, all in `assets/last_part/`. |

Provide the audio assets yourself, with appropriate usage rights, or adjust the scripts to use your own files. The music filename above identifies a local input; it is not included in the repository.

Generate the conversation shots using [storyboard.md](storyboard.md), attaching each shot’s listed image and audio references to the generation request. Save the finished clips at their corresponding storyboard paths.

If a shot contains unwanted music, run:

```bash
bash scripts/eluate.sh assets/scene1.mp4
```

This produces `assets/scene1-clean.mp4`. Review the result, then put the cleaned clip at the original storyboard path or update the video link. For the assembly script’s music timing, keep the basenames `scene1.mp4` and `scene50.mp4`.

## Build the film

Run these commands from the repository root after preparing the media.

Render the 59-second opening. This script uses paths relative to its working directory, so run it from `scripts/`:

```bash
(cd scripts && sh intro_gen.sh)
```

Render the ending and credits:

```bash
bash scripts/ending_gen.sh
```

These create `assets/cs_opening.mp4` and `assets/cs_ending.mp4`. If you already have those rendered files, you can skip their generation.

Check the inputs and music timing before encoding:

```bash
bash scripts/build_video.sh --dry-run storyboard.md output.mp4
```

The dry run still requires both score files, the ending, all storyboard clips, and ffprobe. It checks the media and reports the score’s start time and duration without encoding video.

Build the final film:

```bash
bash scripts/build_video.sh storyboard.md output.mp4
```

The default arguments are `storyboard.md` and `output.mp4`, so `bash scripts/build_video.sh` also works. The build:

- Normalizes clips to 1920 × 1080 at 30 fps, preserving their aspect ratio with padding.
- Encodes video with H.264 and audio with AAC at 48 kHz stereo.
- Concatenates the storyboard clips and places `assets/cs_ending.mp4` last, removing any existing occurrence of that ending from the clip list.
- Joins the two score parts with a four-second crossfade.
- Mixes the score from the start of `scene1.mp4` through the end of `scene50.mp4`, with a two-second fade-out.

This is an assembly script tailored to this film: the score paths, scene boundary filenames, ending path, and output format are defined in the script. It upscales the storyboard’s 480p footage to a 1080p output frame; it does not generate additional visual detail. All clips should contain an audio track for the final audio mix.

Adjust the conversation score level with:

```bash
MUSIC_VOLUME=0.08 bash scripts/build_video.sh storyboard.md output.mp4
```

The default is `0.12`. The ending script separately supports `VOICE_VOLUME` (default `2.0`), `MUSIC_VOLUME` (default `0.06`), `MUSIC` (an alternative local music path), and `CREDITS_DURATION` (default `13` seconds, minimum `6`). For example, render the ending without music:

```bash
MUSIC_VOLUME=0 bash scripts/ending_gen.sh
```

The render scripts overwrite their output files. Temporary assembly files are removed when the build and ending scripts exit.

## Create text stills

To render narration text over an image, install Pillow in your Python environment and run:

```bash
python3 scripts/add_text.py   assets/first_part/fp_01.png   assets/first_part/screen1.txt   assets/first_part/screen_01.png
```

The utility crops the image to 1920 × 1080, darkens it, wraps the text, and reduces the font size to fit. Available options are `--font-size`, `--darken`, `--margin`, and `--font`.

## Credits and rights

Story and film project by **Laszlo Fazekas**. The story was inspired by Andy Weir’s *The Egg* and reimagines its themes through science fiction, including mind uploading and Dyson swarms.

**The original story is protected by copyright.** The book’s free availability does not waive copyright or grant permission to reproduce or adapt the story.

The storyboard states: “Copyright © 2026 Laszlo Fazekas, All rights reserved.” No separate license file is currently provided. Publication of the source materials does not itself grant an open-source or media reuse license.

Enjoyed the project? **[Watch and share the film](https://www.youtube.com/watch?v=553P0FnphWg)** and **[get the book for free](https://simulatedrealitybook.com/)**.
