# RemarkableBluetoothAudio

Sound from your reMarkable to Bluetooth headphones and speakers, set up from the tablet's own Settings.

The Bluetooth page of the settings gets a volume control and a test sound. Other programs can send audio through one command, [`btaudio`](docs/btaudio.md).

> **Works on** reMarkable Paper Pro Move with software **3.29.1.0**, the only tablet it has been tested on, with two pairs of headphones (X7 and JBL TUNE660NC). The Paper Pro has Bluetooth too and may work. The reMarkable 1 and 2 have no Bluetooth.

<p align="center"><img src="images/settings.png" width="360" alt="The Bluetooth page in Settings, with the volume and the test sound at the bottom"></p>

The panel follows the language of the tablet: Italian, as above, or English for all the others.

**This is not a player.** It gives the tablet audio, so that other extensions can use it. If you want to listen to music, see [rm-music](https://github.com/audreyt/rm-music).

## Credits

- [**@rmitchellscott**](https://github.com/rmitchellscott): [xovi-bluetoothsettings](https://github.com/rmitchellscott/xovi-bluetoothsettings), the Bluetooth page that this project extends. Turning Bluetooth on, searching and pairing are all his work.
- [**@asivery**](https://github.com/asivery): [xovi](https://github.com/asivery/xovi), [qt-resource-rebuilder and qt-command-executor](https://github.com/asivery/rm-xovi-extensions).
- [**@arkq**](https://github.com/arkq) (Arkadiusz Bokowy): [BlueALSA](https://github.com/arkq/bluez-alsa), which sends the audio to the headphones.
- [**Debian**](https://www.debian.org/), for the ready-made programs.
- [**@audreyt**](https://github.com/audreyt): [rm-music](https://github.com/audreyt/rm-music), an earlier, independent project that also uses BlueALSA on the Paper Pro Move.

## Support

If you find this useful, you can [☕ **buy me a coffee with PayPal**](https://paypal.me/ansferRem). Thank you!

## Install

You need, on the tablet, developer mode, [xovi](https://github.com/asivery/rm-xovi-extensions) with qt-resource-rebuilder and qt-command-executor, and something that starts xovi after a reboot, such as [xovi-tripletap](https://github.com/rmitchellscott/xovi-tripletap). On the computer, Python 3.8 or later, `ssh` and an internet connection.

1. Download this repository and unpack it.
2. Close any open note on the tablet: the interface will restart.
3. Open a terminal in the folder and run the installer with the address of the tablet:

   ```sh
   python3 install.py 192.168.1.50
   ```

   On Windows, use `py` instead of `python3`. Over USB, the address is `10.11.99.1`.
4. Type the tablet's password when `ssh` asks for it. The installer never sees it.

The installer checks the tablet first. If something is missing, it says what and changes nothing. If the interface doesn't start afterwards, it puts back what was there. It also installs the Bluetooth page, unless you already have it.

| Command | What it does |
|---|---|
| `python3 install.py --check ADDRESS` | Only checks the tablet |
| `python3 install.py --uninstall ADDRESS` | Removes it. The Bluetooth page stays |
| `python3 install.py --build FILE` | Only writes the package for the tablet, without connecting |

## Use

1. Open **Settings > Bluetooth** and turn it on.
2. Put the headphones in pairing mode, tap **Scan for devices**, then the headphones and **Pair**.
3. The audio panel appears at the bottom once they are connected. The volume starts at 50% and is remembered for each device.

## Good to know

- **Battery:** while headphones are connected, the Bluetooth page can keep the tablet awake. Disconnect them, or turn Bluetooth off, when you have finished.
- **Two devices at once:** the sound goes to only one of them, the first in the system's list. To choose, disconnect the other.
- **After a reboot** Bluetooth is off. Start xovi and turn it on from Settings.
- **After a software update**, run `~/xovi/rebuild_hashtable` and the installer again. It refuses to install on a version it doesn't fit.
- **The first sound** after a pause may take a few seconds: some headphones close the audio channel when idle, and `btaudio` tries again.

## How it works

The tablet has a Bluetooth chip and BlueZ, but no sound system at all: the kernel has no sound card and no sound modules. None is needed, because BlueALSA encodes the audio (SBC) and sends it straight to the headphones.

| Where | What |
|---|---|
| `~/.local/share/remarkable-bluetooth-audio/` | `btaudio`, the panel, the programs and libraries from Debian |
| `~/xovi/exthome/qt-resource-rebuilder/` | `bluetoothAudio.qmd`, which adds the panel to the page |
| `~/.config/remarkable-bluetooth-audio/` | The volume of each device |
| `/etc/dbus-1/system.d/org.bluealsa.conf` | Lets BlueALSA start. This folder is in memory: the file disappears with a reboot |

The system partition is not changed. The programs aren't in this repository: the installer downloads them from Debian 13, at the versions listed in [`payload/packages.txt`](payload/packages.txt), and checks each one against its SHA-256.

`tools/test_install.sh HASHTAB` tries the installer in a temporary folder on the computer, with a copy of the tablet's `hashtab`.

## Licence

[MIT](LICENSE) for the code in this repository. The Bluetooth page (GPL-3.0) and the Debian packages, each with its own licence, are downloaded from their authors.
