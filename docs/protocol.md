# What we learned about the receiver

Everything here comes from one receiver. "Likely" means inferred, not proven.

`AA BB` stands for two bytes that are probably unique to this keyboard. They were replaced before publishing.

## The receiver

| | |
|---|---|
| USB ID | `1EA7:0169`, calls itself "2.4G Keyboard" |
| Likely chip family | HS6209, because Battery Hub lists this ID with that family |
| Private channel | Usage page `FFB5`, usage `0001`, report ID `B5`, 8 bytes in and 8 bytes out |
| Standard battery reading | None in its USB description, and Windows stores none |

The same USB ID is used by other keyboards and mice, so yours may behave differently.

## Commands

Every command is 8 bytes, starts with `B5`, and is filled with zeros at the end.

| Command | Reply | Meaning |
|---|---|---|
| `B5 01` | `B5 01 01 38 …` | Status. `38` is 56 in decimal and never changed. Bytes after it are left over from earlier messages |
| `B5 02` | 64 messages, 256 bytes | Memory bank, almost all zeros |
| `B5 04` | `B5 04 01 00 …` | Unknown, never changed |
| `B5 05` | 64 messages, 256 bytes | Memory bank with the radio buffer and settings |
| `B5 05 [address] [length]` | Only the bytes asked for | Tested only as `B5 05 70 08`. About 19 times faster than a full read |
| `B5 20` | `B5 20 00 15 43 07 00 10` | Fixed, probably an ID or version |
| `B5 23` | `B5 23 23 00 61 01 81 02` | Fixed |
| `B5 29` | `B5 29 5A CC C2 AA BB C2` | Fixed, probably the pairing ID. The PopGo also has `5A CC C2` |
| `B5 2A` | `B5 2A 00 FF 01 3F FF …` | Fixed |
| `B5 2B` | `B5 2B 00 FF FF 3F F0 …` | Fixed |
| `B5 21`, `22`, `24`–`28` | No reply | No change seen in memory |
| **`B5 2F`** | **No reply** | **Changed memory. Don't send it** |

**Never sent:** `B5 2C`, `2D` and `2E`, which answer on the Acer PopGo, and every other command.

No reply doesn't mean nothing happened. `B5 2F` was silent too.

## Memory bank `05`

| Address | Contents | How sure |
|---|---|---|
| `02` | Normally `08`; became `00` after `B5 2F` | Observed; purpose unknown |
| `70` | Changes constantly, with the same mix of values for both battery pairs | Observed |
| `71`–`77` | Radio buffer: key presses, connect messages and background data | Observed |
| `80`–`8F` | 16 different numbers from 2 to 80, probably the radio channel list | Likely |
| `91`–`93`, `98`–`9A` | `5A CC C2` and `AA BB C2`, probably the pairing ID | Likely |
| `E0`–`FF` | Working memory that shifts around | Likely |

## Messages

| Message | Where | Meaning |
|---|---|---|
| `B5-69-AA-BB-C2-B5-x9-11` | Sent to the PC | The keyboard connected. Only `x` changes. It can repeat, so there are more of these than switch-ons |
| `43-00-C2-B5-x9-11-00` | Radio buffer | Same event, seen in the buffer |
| `43-00-FC-50-FC-50-02`, `1B-F3-FC-50-FC-50-02` | Radio buffer | The receiver's own background data, present even with the keyboard off |
| `02-00-00-00-00-00-00` | Radio buffer | Left Shift |
| `00-[key]-00-00-00-00-00` | Radio buffer | A normal key press |

The digit `x` usually goes up by 3 or 4 each time and wraps around at 16. There are also 16 numbers in the likely channel list, so it may be a position in that list.

## The `B5 2F` problem

1. We sent `B5 21`, `22` and `24`–`28` once each. None replied, and no normally stable memory value changed.
2. We sent `B5 2F` once. It didn't reply, but address `02` went from `08` to `00`. It had been `08` in all 2,286 reads we saved before that. The script stopped by itself.
3. The radio buffer was then identical in three reads in a row. In every other snapshot it changed between reads. This suggests that the receiver's radio activity had stopped.
4. Typing over 2.4G didn't work, and still didn't after replugging the receiver.
5. Typing came back after the keyboard's batteries were changed.
6. Address `02` then read `08` again.

**Likely explanation:** `B5 2F` disturbed the receiver, replugging reset it, and changing the batteries restarted the keyboard so it could reconnect.

**This isn't proven.** We don't know which battery pair was in. If it was the nearly empty one, it may have run flat at the same moment.

**If it happens to you:** replug the receiver, switch the keyboard off and on, then try fresh batteries.
