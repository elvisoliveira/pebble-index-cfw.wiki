# Flash memory map

The external flash holds 256 KB. Everything below is a physical offset in that chip.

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

The first 64 bytes of the application slot describe the image. The layout is the SDK's
`mkimage` format:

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

Only the first twelve bytes are load-bearing. Version and timestamp are free-form; the
boot code ignores them.

**Size limit:** the boot code rejects a body of `0x8000` bytes or more, and the 64-byte
header comes out of the same budget, so the practical ceiling for the body is `0x7FC0`
(32,704 bytes). The stock application uses about 29 KB of it; the CFW, about 19 KB.

The valid flag lives at physical `0x5002`. It is the single byte that decides whether the
ring boots its application or falls back to recovery — see
[How the ring boots](How-the-ring-boots).

## The event log

At `0x1F000`: the marker `AD DE AD DE` followed by four 12-byte slots. Freshly cleared,
the slots read as `0xFF`. The failsafe stamps one slot per boot attempt and gives up on
the image once all four are used.

## A warning about addresses

The addresses the phone app uses over Bluetooth — `0x40060000`, `0x40060002` and friends
— are **not** offsets into this chip. They are record identifiers that the firmware
translates through a table of its own. Writing to `0x40060002` does not touch the valid
flag at `0x5002`; it lands in the event log.

That translation is documented in
[Telesto](https://github.com/elvisoliveira/pebble-index-flasher/wiki/Telesto) in the
flasher wiki.
