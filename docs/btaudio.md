# btaudio

The command that other programs can use to play audio on Bluetooth headphones:

```
/home/root/.local/share/remarkable-bluetooth-audio/btaudio
```

| Command | What it does |
|---|---|
| `status` | Says what is connected. Starts BlueALSA if Bluetooth is on |
| `on`, `off` | Turns Bluetooth on or off |
| `connect [MAC]` | Connects the given device, or the first paired one that plays audio |
| `vol up`, `vol down`, `vol 0-100` | Changes the volume |
| `play FILE.wav` | Plays a file and waits for the end |
| `play - [RATE [CHANNELS]]` | Plays raw audio from standard input: signed 16 bit, little endian. Default: 48000 Hz, 2 channels |
| `stop` | Stops what is playing |
| `test` | Plays the test sound |

Any sample rate, mono or stereo, is converted to what the headphones are using. The conversion is simple and fine for speech; for music, prefer 48 kHz files.

## Answers

`status`, `on`, `off`, `connect` and `vol` print one line:

```
on=1;lang=en;ready=1;vol=60;mac=00:11:22:33:44:55;name=My headphones
```

- `on`: Bluetooth is on (1) or off (0).
- `lang`: the language of the tablet.
- `ready`: the audio channel is open. When it is 0 there is no `vol`.
- `mac`, `name`: the audio device. They are missing if none is connected. `name` is always last, because it can contain any character.

`play` and `test` print one line when they end:

| Answer | Exit code | Meaning |
|---|---|---|
| `play=ok` | 0 | Played to the end |
| `play=failed` | 1 | The headphones didn't answer, or the audio was interrupted |
| `play=nodevice` | 2 | No audio device is paired |
| `play=nofile` | 4 | The file can't be read |
| (nothing) | 5 | Stopped by `stop` or by another `play` |

## Notes

- One sound at a time: a new `play` stops the previous one.
- `play` connects a paired device by itself if needed, but doesn't turn Bluetooth on.
- The tablet stays awake while `play` is running, and for a minute at most if it is killed abruptly.
- Audio from standard input starts as soon as it arrives, so a program can produce it while it is playing. For example, mono speech at 22050 Hz:

  ```sh
  some-voice-program | btaudio play - 22050 1
  ```
