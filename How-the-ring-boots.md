# How the ring boots

The ring holds two independent programs in flash: the **failsafe** at `0x00000` and the
**application** at `0x05000`. The failsafe always runs first and decides whether the
application is fit to run.

This is what makes alternative firmware possible. The CFW replaces the application; the
failsafe stays untouched and remains the way back. Think of a PC with a proprietary BIOS
running Linux: the failsafe is the BIOS, it belongs to the manufacturer, and this project
never touches it. Once the CFW is installed, nothing from the factory application runs
any more.

The CFW is installed the same way official updates are: pushed over Bluetooth through the
ring's normal update flow, landing in the application slot (see
[How firmware gets onto the ring](https://github.com/elvisoliveira/pebble-index-flasher/wiki/How-firmware-gets-onto-the-ring)
in the flasher wiki).

---

## The sequence

1. The failsafe starts.
2. It reads the 64-byte header at the start of the application slot and checks four
   things: the signature is `0x7051`, the valid flag is `0xAA`, the code size is below
   `0x8000`, and the CRC32 of the body matches the value in the header.
3. It checks the boot-attempt counter.
4. If everything passes, it jumps to the application. Otherwise it stays in recovery
   mode, advertising over Bluetooth and waiting for a new image.

There is **no cryptographic signature**. The CRC32 protects against a corrupted
transfer, not against unauthorised firmware, so any well-formed image boots.

## Flash layout

The flash holds 256 KB. All offsets below are physical offsets in that chip.

| Offset | Size | Contents |
|---|---|---|
| `0x00000` | ~19 KB | Failsafe image, with its own header (`0x7050`, length big-endian) |
| `0x04B80` | — | End of the failsafe; erased up to `0x05000` |
| `0x05000` | up to 32 KB | **Application image** — header plus body. The CFW's slot |
| `0x0D000` | 12 KB | Crash log |
| `0x12000` | — | Data store |
| `0x1F000` | — | Event log, including the boot-attempt counter |
| `0x20000` | — | Collections — measurements awaiting sync |

## The application header

The first 64 bytes of the application slot describe the image, in the SDK's `mkimage`
format:

| Offset | Size | Field |
|---|---|---|
| 0 | 2 | Signature — `0x70 0x51` |
| 2 | 1 | **Valid flag** — `0xAA` means bootable |
| 3 | 1 | Image ID |
| 4 | 4 | Body size, little-endian |
| 8 | 4 | CRC32 of the body (plain IEEE CRC32) |
| 12 | 16 | Version string |
| 28 | 4 | Timestamp |
| 32 | 32 | Flags and reserved |

Only the first twelve bytes are load-bearing; the boot code ignores version and
timestamp.

**Size limit:** the boot code rejects a body of `0x8000` bytes or more, and the 64-byte
header comes out of the same budget, so the ceiling for the body is `0x7FC0` (32,704
bytes). The stock application uses about 29 KB of it, the CFW about 16 KB.

## The boot-attempt counter

A valid header is not enough. The failsafe keeps a log of boot attempts at `0x1F000`: the
marker `AD DE AD DE` followed by four 12-byte slots, which read as `0xFF` when clear.

- On each boot the failsafe fills the first free slot.
- A healthy application is expected to **clear the log** once it is up. The stock
  firmware does this on a timer, retrying once a second until the flash is ready.
- With all four slots filled, the failsafe **refuses to boot the application**, even with
  a perfectly valid header, and stays in recovery.

So firmware that boots but dies before reporting back gets four chances and is then
locked out automatically. The CFW clears the log for the same reason the stock firmware
does; without it, it would disable itself after the fourth boot.

The failsafe also clears the valid flag on its own after repeated failed attempts. On the
kit, with a deliberately inert image and six resets, exactly one byte of the whole 256 KB
changed: the valid flag, from `0xAA` to `0x00`. The image was never executed.

## Going back to failsafe

One byte separates the application from recovery mode: the **valid flag** at physical
`0x5002`, offset 2 of the header. Write anything other than `0xAA` there and the next
boot lands in the failsafe.

The CFW offers two ways to do it, and both come down to that byte:

- **Five quick clicks**, each within about 1.5 s of the last. The ring drops to failsafe
  in roughly seven seconds.
- A **Bluetooth command**, which works even if the button is broken.

The control point lives on service `18424398-7cbc-11e9-8f9e-2a86e4085a59`,
characteristic `2d86686a-53dc-25b3-0c4a-f0e10c8dee20`:

| Write | Effect |
|---|---|
| `00` | Go to failsafe. Identical to the five-click gesture |
| `01` … | Send the last recording to the phone |

That is the whole surface: the control point can drop the ring to failsafe and hand out
the last recording, and nothing else. It cannot write flash directly, so there is no way
to use it to reach — or damage — any region on its own.

Restoring the stock firmware once the ring is in failsafe is the failsafe's job, not the
CFW's. See
[Recovering a stock ring](https://github.com/elvisoliveira/pebble-index-flasher/wiki/Recovering-a-stock-ring)
in the flasher wiki.

## No Bluetooth security

There is none, and for now that is deliberate. The CFW does not pair or bond (Bluetooth
security is compiled out), and the control point accepts writes from any phone in range.
Two things follow:

- Anyone in range can pull the last recording off the ring, the same way the companion
  app does. Treat a clip as public until it has been fetched and released.
- Anyone in range can send `00` and drop the ring into failsafe. That is recoverable,
  but it is a remote reset with no confirmation.

Both were acceptable for a click counter; they matter now that the ring records audio.
Bonding or a simple unlock token would close them; neither is implemented yet.

## Can it brick?

Very unlikely, but yes. While the CFW runs, every line of code on the ring comes from this
project, and the failsafe catches most failures on its own:

- Crashes, hangs and watchdog resets land in the failsafe instead of freezing the ring.
- Firmware that never reports back healthy gets [four boots](#the-boot-attempt-counter)
  and is then locked out.
- The five-click gesture and the `00` command are manual ways back.

To actually brick the ring, an image would have to boot well enough to get past all of
that and then lose both the button and Bluetooth. If that ever happens, the last resort is
the debug port, which means opening the ring — see
[Debug pads](Inside-the-ring#debug-pads-swd). That is why this project says
"recoverable", not "unbrickable".

## What the failsafe cannot do

The failsafe cannot update itself: the address map it uses has no entry for its own
region, and there is no failsafe image in the official update manifest either, so it is
never replaced over the air. That is a limitation and a safety property at once, since the mechanism that
installs firmware cannot damage the recovery program.

It also reads a field from the chip's OTP memory and will not bring up the radio unless
it matches, which is why a ring's failsafe image cannot be exercised on a development
kit.

## A warning about addresses

The addresses the phone app uses over Bluetooth, `0x40060000` and friends, are **not**
offsets into the flash. They are record identifiers the firmware translates through a
table of its own. Writing to `0x40060002` does not touch the valid flag at `0x5002`; it
lands in the event log.

That translation is documented in
[Telesto](https://github.com/elvisoliveira/pebble-index-flasher/wiki/Telesto) in the
flasher wiki.
