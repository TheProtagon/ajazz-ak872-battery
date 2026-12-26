# Gaps in the experiment

This experiment supports "we didn't find a battery level over 2.4G". It doesn't prove that the keyboard never sends one.

## Biggest gaps

| Gap | Why it matters | What would close it |
|---|---|---|
| **No positive control.** The method was never tried on a device known to send its battery level over 2.4G | We can't show that it would have caught a battery message. Seeing key presses and connect messages is only partial proof | Run `fast.ps1`, adapted to the device, on a mouse or keyboard whose own app shows its battery over the same kind of receiver |
| **Short recordings.** The longest was 100 seconds | A report sent every few minutes would be missed | Record for 30 to 60 minutes with the keyboard on and idle, then again while typing test text |
| **Two battery levels only**, about 2% and 100% | A value that changes only in between, or in coarse steps, could look fixed | Test several pairs at different voltages, for example 1.5, 1.3, 1.2 and 1.1 V per cell |
| **One keyboard and one receiver** | Other devices share this USB ID and may differ | Repeat on another AK872, and on another device with `1EA7:0169` |
| **No return test.** The snapshots went from old to new, but not back | A difference caused by time could be mistaken for a battery difference, or hide one | Swap old, new, old, new, and take a snapshot each time |
| **No voltmeter.** Levels came from an iPad, which first showed 5–10% for the old pair, then 2% | The real battery state is only roughly known | Measure each cell before and after every run |

## Gaps in how we ran it

| Gap | What would close it |
|---|---|
| We didn't confirm that the low-battery light was blinking during the old-pair recordings | Film the light, or note its state for each run |
| We never recorded the moment the light starts blinking, when a warning would be most likely | Record continuously while a weak pair runs down |
| Switch-on times were inferred from connect messages, which can repeat | Note each switch-on by hand, or film it |
| The first listening runs weren't matched: 3 messages with the old pair, 34 with the new | Use the same number of switch-ons and the same timing |
| The first snapshot was taken with the keyboard still in Bluetooth mode, and we didn't record which batteries were in | Record the mode and battery pair for every run |
| The battery pair wasn't recorded for the last two tests (`status-variants` and `gap-commands`) | As above |
| The status replies from 08:11 to 08:13 were copied from the screen, because `query.ps1` doesn't save a file | Save the replies to a file |
| One fast recording was still running while the user typed | Mask key presses, or wait for a finish signal |

## Gaps in what we could see

- **Only what the receiver keeps.** It could discard a battery message before it reaches readable memory. Capturing the radio signal directly would show this.
- **Small blind spots.** The fast recordings checked the buffer about every 4 ms. One read timed out for about 0.1 seconds, and the full connect message was missed in the buffer for 1 of the old pair's 5 switch-ons.
- **Our polling may have an effect.** Asking the receiver 248 times a second could change how it behaves.
- **No vendor app.** We found no AJAZZ software for the AK872, so we couldn't watch how an official app asks for the battery.
- **Untested commands.** Most of the 256 possible commands were never sent. After `B5 2F`, we don't recommend trying them on a keyboard you need.

## Gaps in the analysis

- **Three passes per snapshot.** With 554 byte positions and only three readings each, some will differ by chance. We looked at each one by hand and didn't use a formal statistical test.
- **Reads aren't independent.** Tens of thousands of fast reads sound like a lot, but they cover only about 3 minutes and 14 connect messages.
- **Meanings are inferred.** Most descriptions in [protocol.md](protocol.md) are educated guesses, partly based on other devices.

## Gaps in the `B5 2F` finding

- It was sent once and never repeated.
- It came right after seven other new commands, so one of those could have contributed.
- About 54 addresses that normally move weren't checked for changes.
- We didn't test typing immediately before sending it.
- The fix included a battery swap, so we can't separate "the keyboard needed a restart" from "the batteries were flat".

Repeating it would answer these, but it could stop the keyboard from working. Only try it on hardware you can afford to lose.

## The most useful next tests

1. A 30 to 60 minute idle recording with `fast.ps1`.
2. The same method on a device known to report its battery over this kind of receiver.
3. An old, new, old, new swap with a voltmeter.

If you try any of these, please open an issue with what you found, even if it's "nothing".
