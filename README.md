# Can you read an AJAZZ AK872's battery over 2.4G?

**Not as far as we could find.** The keyboard's 2.4G receiver (USB ID `1EA7:0169`) answers a battery-style question, but always with a fixed 56. We found no battery level in its readable memory or in the radio messages we could see.

Bluetooth does report a level. An iPad showed about 2% for a nearly empty pair of AAAs and 100% for a new pair, while the receiver said 56 for both.

This is a small experiment on one keyboard, with real gaps. The main ones are [listed below](#main-gaps), and the rest are in [docs/gaps.md](docs/gaps.md).

> [!WARNING]
> **Don't send `B5 2F` to this receiver.** We sent it once. It changed the receiver's memory, and typing stopped until the receiver was replugged and the keyboard's batteries were changed. See [docs/protocol.md](docs/protocol.md#the-b5-2f-problem).

## If you just want your battery level

Connect the keyboard to a phone, tablet or PC over Bluetooth and check the percentage there.

If an app shows a steady 56% for a keyboard or mouse on a receiver like this, be suspicious. An Acer PopGo mouse and an HP mouse that use the same commands return the same byte.

## What we tested

One AJAZZ AK872 on Windows 10, on 26 December 2026. "Old" is a pair of AAAs at about 2%, and "new" is a pair at 100%, both according to an iPad over Bluetooth.

| Test | Old pair | New pair | Outcome |
|---|---|---|---|
| Listen only, while switching on and off | 3 messages | 34 messages | One digit changes, but it cycles by itself |
| Ask for status (`B5 01`) | 56, six times | 56, six times | Fixed value |
| Snapshot of nine known commands, three passes | 554 byte positions | 554 byte positions | 514 never change; none follows the battery |
| Watch the radio buffer, about 14 reads a second | 423 reads | 422 reads | Same messages in both |
| Record all readable memory during switch-on | 1,139 reads | 1,138 reads | No battery message |
| Read only the radio buffer, 248 times a second | 24,787 reads | 22,337 reads | No battery message |
| Status with an extra number (`B5 01 01`, `B5 01 02`) | Pair not recorded | | Same reply as plain `B5 01` |
| Eight untried commands (`21`, `22`, `24`–`28`, `2F`) | Pair not recorded | | No replies; `2F` caused a problem |

What we learned about the receiver's commands, memory and messages is in [docs/protocol.md](docs/protocol.md).

## Main gaps

1. **No positive control.** We never tried the method on a device known to send its battery level over 2.4G, so we can't show that it would have caught one.
2. **Short recordings.** The longest was 100 seconds. A report sent every few minutes would be missed.
3. **A small sample.** One keyboard, one receiver, and nothing between about 2% and 100%.
4. **No return test.** The snapshots went from the old pair to the new pair, but not back again.
5. **No voltmeter.** The battery levels came from an iPad, and its first reading for the old pair was 5–10% before it settled at 2%.

If you have this receiver, [docs/gaps.md](docs/gaps.md) lists tests that would help.

## Wrong turns

These looked right at the time and weren't:

- **The changing digit in the connect message is the battery.** It cycles through the same values with both pairs.
- **56% is a real reading.** It was the same at about 2% and at 100%.
- **56 is a radio channel.** It's the first number in what looks like this receiver's channel list. But the PopGo also answers 56, and its list doesn't contain 56.
- **`43-00-FC-50-FC-50-02` comes from the keyboard.** It continues while the keyboard is off, so it's the receiver's own.

## Rerun the analysis

You need Python 3 and no extra packages. These commands only read the files in `data/`:

```powershell
python analysis/combine.py
python analysis/analyze.py
python analysis/switchon_compare.py
python analysis/fast_compare.py
```

`combine.py` rebuilds `data/all-data.csv`. The large `switchon-*` and `fast-*` recordings aren't in it, and have their own scripts.

## Run the tests yourself

The scripts in `scripts/` talk to a real receiver. They only look for `1EA7:0169`, and need Windows PowerShell 5.1.

| Script | What it does | Commands it sends |
|---|---|---|
| `listen.ps1` | Listens only | None |
| `query.ps1` | Asks for status | `B5 01` |
| `packets.ps1` | Tallies radio buffer messages, with key codes masked | `B5 05` |
| `switchon.ps1` | Records all readable memory over time | `B5 05` |
| `fast.ps1` | Reads only the radio buffer | `B5 05 70 08` |
| `snapshot.ps1` | Saves the replies to the nine known commands | `01` `02` `04` `05` `20` `23` `29` `2A` `2B` |
| `status-variants.ps1` | Asks for status with 0, 1 and 2 | `B5 01` |
| `gap-commands.ps1` | Sends unknown commands. Won't run without `-AcceptRisk` | `21` `22` `24`–`28`, plus known reads |

For example:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\query.ps1
```

`-ExecutionPolicy Bypass` applies only to that one run.

`fast.ps1`, `switchon.ps1`, `packets.ps1` and `snapshot.ps1` also need a name for the recording, such as `-Label old`.

**Recordings can contain what you type.** `switchon.ps1`, `fast.ps1` and `snapshot.ps1` don't mask key presses. Only tap Shift while they run, and clean the files with `analysis/clean.py` before sharing them.

## About the data

The recordings in `data/` were cleaned before publishing:

- Two bytes of what is probably the keyboard's pairing ID were replaced with `AA-BB`.
- Key codes in the radio buffer were replaced with `EE`, or `KK` in the `packets-*` files.

The four analysis scripts above give the same results on the cleaned data as on the originals, apart from those replaced values.

## Credits

The status command and the memory reads came from other people's work:

- [acer-popgo-companion](https://github.com/ksanjeev284/acer-popgo-companion): command list and memory dump from an Acer PopGo mouse
- [Battery Hub](https://github.com/battery-hub/battery-hub): lists `1EA7:0169` for mice, in its `hs6209.js` driver
- [Octans pull request 92](https://github.com/s0ng1v/Octans/pull/92): HP mouse on the same platform, and the source of the address and length format
- [mouse-battery-tray](https://github.com/minghao680/mouse-battery-tray): status command on a `1EA7:0064` receiver
- [Wireless-Device-Battery-Monitor issue 4612](https://github.com/krisgfx9/Wireless-Device-Battery-Monitor/issues/4612): another keyboard with this receiver ID, also with no level over 2.4G

The tests, scripts and write-up were done with [Claude Code](https://claude.com/claude-code). A person handled the keyboard and the batteries.

This project isn't affiliated with AJAZZ. Use it at your own risk.

## Licence

[MIT](LICENSE)
