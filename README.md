# mpv scripts

## scripts/mpv_resume.lua

OSD timestamp readout plus per-file resume positions for mpv (v0.41 API).

| Trigger | Behaviour |
| --- | --- |
| `t` | OSD message with `position / duration (percent)` |
| quit / end of file | last playback position is written to `~/.mpv_resume.json`, keyed by absolute path (URL for streams) |
| file load | seeks to the stored position, if one exists |

Positions below 10s, and positions within 10s of the end, are neither stored nor
resumed; finishing a file drops its entry from the state file.

### Install

```sh
mkdir -p ~/.config/mpv/scripts
cp scripts/mpv_resume.lua ~/.config/mpv/scripts/
```

Or run it ad hoc: `mpv --script=scripts/mpv_resume.lua video.mkv`.

### Note on `mp.utils.read_file` / `mp.utils.write_file`

Those helpers only exist in mpv's JavaScript binding (`DOCS/man/javascript.rst`);
the Lua `mp.utils` module in v0.41 has no file read/write functions. This script
uses `io.open` for I/O and `mp.utils.parse_json` / `mp.utils.format_json` for the
JSON handling.
