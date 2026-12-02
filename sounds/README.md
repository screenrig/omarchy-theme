# screenRIG sound theme

A freedesktop sound theme for the screenRIG Omarchy theme. `screenrig/` is the theme
directory (`index.theme` plus `stereo/*.oga`, Ogg Vorbis q5, 48 kHz stereo).
`python3 generate.py` rebuilds every sound, this table and `preview.png`; it needs
numpy, matplotlib and ffmpeg with libvorbis, and its output is deterministic.

The sounds are one family with the operator panel and the Player startup film. The
panel sounds set the palette: a 1.9 kHz tick, a 130 Hz bloom under a 1.47 kHz note,
a 60–100 Hz thump and a soft fall from 1.1 kHz to 760 Hz, all with millisecond attacks
and short tails. Every event here is built from the same parts: rounded sine voices in
F# major pentatonic around 740 and 1480 Hz, a decaying FM touch that gives each note a
felt tap instead of a beep, a breath of band-passed noise at the onset, and a small
dark room with slight stereo width. Two-note motifs read as the robot's two eyes:
notifications blink twice, unlock and login look up, lock and logout look down, errors
land as a low detuned thump instead of an alarm. The four panel sounds are included as
`screenrig-panel-*.oga` for panel open, focus, select and close.

Notification and UI sounds peak at −9 to −11 dBFS and, where long enough to measure, sit at or below −25 LUFS. Login and logout are normalised to
−26 LUFS integrated. LUFS is listed only where a sound lasts long enough for an
EBU R128 gating block (400 ms).

| event | file | duration (s) | peak (dBFS) | integrated (LUFS) |
|---|---|---:|---:|---:|
| desktop-login | `desktop-login.oga`  | 1.68 | -15.2 | -26.0 |
| desktop-logout | `desktop-logout.oga`  | 1.72 | -14.9 | -26.0 |
| screen-lock | `screen-lock.oga`  | 0.38 | -10.1 |  |
| screen-unlock | `screen-unlock.oga`  | 0.37 | -10.0 |  |
| message-new-instant | `message-new-instant.oga`  | 0.30 | -9.8 |  |
| bell | `bell.oga`  | 0.25 | -11.0 |  |
| window-attention | `window-attention.oga`  | 0.30 | -10.7 |  |
| dialog-warning | `dialog-warning.oga`  | 0.47 | -16.4 | -25.0 |
| dialog-error | `dialog-error.oga`  | 0.51 | -10.2 | -24.9 |
| complete | `complete.oga`  | 0.69 | -14.9 | -24.9 |
| screen-capture | `screen-capture.oga`  | 0.30 | -9.9 |  |
| audio-volume-change | `audio-volume-change.oga`  | 0.07 | -11.2 |  |
| device-added | `device-added.oga`  | 0.42 | -15.6 | -25.0 |
| device-removed | `device-removed.oga`  | 0.41 | -16.0 | -25.0 |
| power-plug | `power-plug.oga`  | 0.61 | -11.7 | -24.9 |
| power-unplug | `power-unplug.oga`  | 0.56 | -13.5 | -25.0 |
| trash-empty | `trash-empty.oga`  | 0.69 | -14.8 | -25.4 |
| message | `message.oga` → message-new-instant.oga | 0.30 | -9.8 |  |
| dialog-information | `dialog-information.oga` → message-new-instant.oga | 0.30 | -9.8 |  |
| bell-window-system | `bell-window-system.oga` → bell.oga | 0.25 | -11.0 |  |
| camera-shutter | `camera-shutter.oga` → screen-capture.oga | 0.30 | -9.9 |  |
| service-login | `service-login.oga` → desktop-login.oga | 1.68 | -15.2 | -26.0 |
| service-logout | `service-logout.oga` → desktop-logout.oga | 1.72 | -14.9 | -26.0 |
| screenrig-panel-pop | `screenrig-panel-pop.oga`  | 0.34 | -9.5 |  |
| screenrig-panel-tick | `screenrig-panel-tick.oga`  | 0.08 | -10.7 |  |
| screenrig-panel-thump | `screenrig-panel-thump.oga`  | 0.26 | -10.2 |  |
| screenrig-panel-back | `screenrig-panel-back.oga`  | 0.20 | -9.7 |  |
