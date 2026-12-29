# serial.blood: concept

A small library for serial ports in [Blood](https://github.com/anomalyco/blood) 0.0.26 (pre-alpha). Repository
`serial.blood`, package and namespace `serial`, MIT.

Blood's standard library can open a device file and wait on it, but it cannot set the speed of a serial port. Programs
had to call `stty` first, which also refuses speeds such as 76800 baud. This library closes that gap. Its first users are
MS/TP in `bacnet.blood` and later `modbus.blood`; it knows nothing of either.

## Rules

- Everything is written in Blood: no C code, no other program called for help. The calls of the operating system are
  declared in Blood (`ffi` in `package.blood`); this is the only place that needs them, so that the libraries on top stay free.
- No call hangs. The port is opened and used non-blocking; every wait has a limit of the caller's choice. The one
  exception is `drain`, which takes as long as the octets take on the line.
- What was set is read back. A driver that does not take a setting is an error, not a surprise on the line.
- Errors are values (`serial.Error`), never ready-made texts.
- Tests use pseudo-terminals that the tests make themselves, never a real port.

## Version 0.1.0 (Linux, x86-64 and arm64): built, not yet published

- Open a port with speed (any number), data bits, parity and stop bits; change them later; close it.
- Read what arrived within a time; write with a time limit for standing still; wait until everything has left; throw away what arrived.
- One owner: a port that another program holds is `InUse`.
- The port never becomes the controlling terminal of the program (`O_NOCTTY`): a service survives a line that hangs up.
- How long octets take on the line, for protocols that live by silences (Modbus RTU, MS/TP).
- The list of the ports of the computer, with the name of the USB adapter.

## Decided

- **`struct termios2` with `BOTHER`** instead of the older call: the speed is a number, so 76800 and 250000 work.
- **Own declarations of `open`, `read`, `write` and `close`** besides `ioctl` and `flock`: with those of `std.os.Libc` every user
  would need `ffi` too, with ours `allow_ffi` for this package is enough (and `caps: [.Fs]`, for the list).
- **One owner by `flock` and `TIOCEXCL`.** A port that is already locked or exclusive is left as it is.
- **A speed may be off by 2 %** when read back: a clock divider rarely meets it exactly.
- **The list comes from `/sys/class/tty`** and opens no port.
- **Bytes with a wrong parity arrive as 0.** The checksum of the protocol finds them; dropping them would move the rest.

## Later

- The RS-485 mode of the kernel (switching between sending and receiving), for adapters that do not do it themselves.
- Control lines (RTS, DTR), hardware flow control.
- macOS and Windows: other calls, so a file of their own for each.
- Offer it to Blood, as a package or for `std`.

## Not shown yet

A pseudo-terminal has no speed and drops parity. Real speeds, parity and unplugging need a test with an adapter.
So does closing a port with output still waiting: the Linux driver may then hold `close` until it is sent.
The tests have not been run on arm64.
