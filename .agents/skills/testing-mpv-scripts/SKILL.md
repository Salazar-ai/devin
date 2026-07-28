---
name: testing-mpv-scripts
description: How to test mpv Lua scripts (e.g. scripts/mpv_resume.lua) end-to-end in the GUI on this box — making test media, driving mpv with real keypresses, capturing short-lived OSD messages, and inspecting state files.
---

# Testing mpv Lua scripts in the GUI

## Environment
- mpv is installed from Ubuntu apt (**0.34.1**); mpv 0.41 is *not* available in apt. Do not try to
  build mpv from source for a test run — check whether the script only uses APIs stable since
  ~0.33 (`mp.add_key_binding`, `observe_property`, `register_event`, `expand-path`, `utils.parse_json`)
  and note the version difference as a caveat in the report instead.
- `ffmpeg` is installed. Make deterministic test media with a burnt-in counter so the on-screen
  frame itself proves the playback position:
  ```
  ffmpeg -f lavfi -i "testsrc=size=640x480:rate=25:duration=180" \
         -f lavfi -i "sine=frequency=440:duration=180" -shortest -y /tmp/testvideo.mp4
  ```
  Use `testsrc2` + a different sine frequency for a second, visually distinct playlist item.
- Vulkan/vdpau fail on this box; mpv falls back to the SDL VO with a warning. That is harmless —
  a real window still appears on `:0` and the OSD/OSC render fine.
- `XDG_RUNTIME_DIR not set` and ALSA config errors in the log are also expected noise here.

## Running mpv under test
```
mpv --script=/abs/path/script.lua --msg-level=all=v /tmp/testvideo.mp4 > /tmp/mpv_caseN.log 2>&1 &
```
- Always pass `--msg-level=all=v` and keep the log: `msg.info` / `msg.warn` output from the script
  (prefixed with the script name, e.g. `[mpv_resume]`) is the cheapest ground truth.
- Send keys as **real focused keypresses** with the computer tool (click the mpv title bar first to
  focus, then `key`). `xdotool key --window <id>` does NOT reach the SDL VO reliably.
- Move the mouse over the video before pressing a key to reveal mpv's OSC (its own clock), which
  gives an independent cross-check of any timestamp the script prints.
- Useful default bindings: `t`-style script keys, `Right` = +5 s, `Up` = +60 s, `>` = playlist-next,
  `q` = quit (triggers `shutdown`).
- Kill leftovers with `pkill -x mpv`. **Never** use `pkill -f <script name>` — the pattern matches
  your own shell command and kills the shell session.

## Capturing short-lived OSD messages
`mp.osd_message(..., 3)` expires long before a screenshot round-trip completes. To capture it:
```
(mpv --script=... file.mp4 &) ; ffmpeg -y -f x11grab -framerate 5 -video_size 1280x960 -i :0 -t 8 /tmp/launch.mp4
ffmpeg -i /tmp/launch.mp4 -vf fps=5 /tmp/frames_%03d.png
montage /tmp/frames_0{09,10,11,12}.png -crop 660x120+460+370 -tile 2x2 -geometry +2+2 /tmp/m.png
```
then read the montage. `import -window root` in a loop is too slow (~0.5 s/frame) to catch a 3 s OSD
that fires during startup. Note the real display here is 1600x1200 while the computer-tool
coordinate space is 1024x768 (factor 1.5625) — scale crop offsets accordingly.

## State-file scripts (resume/history/watch-later style)
- Reset between cases: `rm -f ~/.mpv_resume.json`; back up any pre-existing file first.
- Pre-seed a position instead of waiting minutes: `echo '{"/tmp/testvideo.mp4":165.0}' > ~/.mpv_resume.json`.
- Verify with `python3 -c "import json;print(json.load(open(...)))"` so malformed output is obvious.
- Adversarial cases that actually find bugs: below-threshold position, watched-to-the-end
  (should the entry be deleted?), garbage/corrupt state file, playlist advance (`>`) while mpv is
  still running (proves `end-file`, not just `shutdown`), and SIGTERM instead of `q`.
- **Known trap:** at `end-file` / `shutdown` the `duration` property is already `nil`, so any logic
  like `duration ~= nil and pos > duration - margin` silently evaluates to false at save time.
  Scripts must cache `duration` (like they cache `time-pos`) or "finished" handling will never fire.
  If a "forget finished files" behaviour appears not to work, instrument a **copy** of the script in
  `/tmp` with `msg.info` printing the property values at save time — do not edit the repo file.

## Devin Secrets Needed
None — everything runs locally against local media.
