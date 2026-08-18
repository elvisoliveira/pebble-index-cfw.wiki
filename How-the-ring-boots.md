# How the ring boots

The ring holds two independent programs in flash: the **failsafe** at `0x00000` and the
**application** at `0x05000`. The failsafe always runs first and decides whether the
application is fit to run.

This is what makes alternative firmware possible. The CFW replaces the application; the
failsafe stays untouched and remains the way back.

---

## The sequence

1. The failsafe starts.
2. It reads the 64-byte header at the start of the application slot and checks four
   things: the signature is `0x7051`, the valid flag is `0xAA`, the code size is below
   `0x8000`, and the CRC32 of the body matches the value in the header.
3. It checks the **boot-attempt counter** (below).
4. If everything passes, it jumps to the application. Otherwise it stays in recovery
   mode, advertising over Bluetooth and waiting for a new image.

There is **no cryptographic signature**. The CRC32 protects against a corrupted
transfer, not against unauthorised firmware — any well-formed image boots.

## The boot-attempt counter

The failsafe does not trust an image just because its header is valid. It keeps a log of
boot attempts in flash, at `0x1F000`: a `0xDEADDEAD` marker followed by four 12-byte
slots.

- On each boot the failsafe fills the first free slot.
- A healthy application is expected to **clear the log** once it is up — rewrite the
  marker and reset the slots to `0xFF`. The stock firmware does this on a timer, retrying
  once a second until the flash is ready.
- With all four slots filled, the failsafe **refuses to boot the application**, even
  though the header is perfectly valid, and stays in recovery.

So firmware that boots but dies before it can report back gets four chances, and is then
locked out automatically. The CFW clears the log for the same reason the stock firmware
does — without it, it would disable itself after the fourth boot.

The failsafe also clears the valid flag on its own after repeated failed attempts. This
was observed on the kit: with a deliberately inert image and six resets, exactly one byte
of the whole 256 KB changed — the valid flag, from `0xAA` to `0x00`. The image was never
executed.

## Going back to failsafe

Only one byte stands between the application and recovery mode: the **valid flag** at
offset 2 of the application header. Write anything other than `0xAA` there and the next
boot lands in the failsafe.

The CFW exposes two ways to do it, and both come down to that single byte:

- **Five quick clicks** (each within about 1.5 s of the last).
- A **Bluetooth command** on its control point.

Recovery from there is the failsafe's job, not the CFW's — see
[Recovering a stock ring](https://github.com/elvisoliveira/pebble-index-flasher/wiki/Recovering-a-stock-ring)
in the flasher wiki.

## What the failsafe cannot do

The failsafe cannot update itself. The address map it uses simply has no entry for its
own region, so there is no supported path to overwrite it from recovery mode. That is a
limitation and a safety property at once: the recovery program cannot be damaged by the
mechanism that installs firmware.

> **Speculation:** the failsafe branches on a field read from the chip's OTP memory,
> which is why it will not bring up the radio on a development kit — a different OTP.
> The exact meaning of that field is unknown.
