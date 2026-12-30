# Changelog

## Unreleased

macOS 15 and newer on Apple silicon, **experimental: NOT TRIED ON ADAPTERS.** Pre-alpha. No public name changed.

- Open, set, read, write, drain, discard, close, control lines, waiting octets and break, on callout devices
  (`/dev/cu.*`). Speeds that termios does not name are set with `IOSSIOSPEED`.
- `list_ports` gives the callout devices with USB vendor and product number, names and serial number, from IOKit; the
  package links the frameworks IOKit and CoreFoundation there. `list` is `Unsupported`.
- Mark and space parity are `Refused`, the RS-485 mode is `Unsupported`. The port is taken with TIOCEXCL alone
  (devices cannot be locked with `flock`).
- `close` waits for the output at most 30 s and then throws the rest away; what the driver still holds is only given
  its time on the line, so after flow control has stopped the line the last octets can be lost.
- After an error of `change` the settings before are set again, as well as that goes.
- `port_tool` names macOS ports in its usage and sentences.
- CI also checks, tests and builds on macOS 15 on Apple silicon, without an adapter.

## 0.3.1

Windows: `write` and `close` keep their limits on a stopped line. Pre-alpha. No public name changed.

**Known problem of 0.3.0:** on Windows a `write` to a line that flow control had stopped could never return (seen with
XOFF and WCH's drivers, with the synchronous calls that 0.3.0 uses). Use 0.3.1 if you use flow control there.

- Reads and writes are overlapped requests: `write` no longer hangs on such a line, it gives `WriteTimeout`.
- `close` after `discard_output` is quick there: what the driver still counts then is not waited for. Without
  `discard_output` it can take 30 s, so call it after a `WriteTimeout` with flow control.
- `close` with flow control does not flush, since a flush has no limit: the adapter gets the time of 128 octets (at
  most half a second), and the last octets could be lost.
- A port whose driver does not give up a request fails with `Disconnected` until it is closed and opened again. No
  driver was seen to do that.
- `open` can fail with `System` code 8: it could not set room aside to keep such a request.
- After `discard_output`, `output_waiting` leaves out what the driver still counted then.
- Measured on Windows 11 with a CH343 and a CH340 and WCH's drivers: both stop on XOFF and with CTS off, a break
  arrives as one octet 0, and `read` and `write` keep short limits. The numbers are in [docs/concept.md](docs/concept.md).

## 0.3.0

Windows. Pre-alpha. The names of 0.2.0 are unchanged, and on Linux the library does what it did. On Windows 11 it was run with a
CH343 and a CH340, both with WCH's drivers, joined to each other; what that showed and what not is in
[docs/concept.md](docs/concept.md).

- Ports on Windows (`COM3` or `\\.\COM12`) can be opened, set, read, written, drained, discarded and closed.
- `list_ports` lists the ports on Linux and on Windows, there with USB vendor and product number and, where the adapter
  has one, the serial number. It needs `System` besides `std.sys.Fs`. There are two functions because `list`, published
  as needing only `std.sys.Fs`, keeps its signature, and Windows is asked through `System`: `list` is `Unsupported`
  there.
- Control lines, waiting octets and break. Of these only `set_rts` and `set_dtr` were run with the adapters, their
  effect on the pins was not seen; `input_lines`, `input_waiting`, `output_waiting` and `set_break` were not tried.
- On Windows `LineErrors.Marked` and `hang_up_on_close` are `Refused`, the RS-485 mode is `Unsupported`, and so is
  `set_rts` while the flow control is `RtsCts`. A driver that refuses the settings as a whole gives `System` with code
  87, and code 31 while setting a port is `System { code: 31 }`.
- On Windows "access denied" at open is `InUse`, so `open` does not give `Denied` there; `list_ports` can, for the
  same code 5.
- On Windows the port is opened with DTR and RTS asserted, and `Port.change` asks for a released DTR or RTS to stay
  released (not tried on adapters).
- On Windows `write` comes back only when nearly everything has been sent, so a very short `timeout_ns` can fail there.
  The limit counts per piece, and a limit of 0 becomes 1 ms, since 0 would mean no limit there. `written` of
  `WriteTimeout` can be too small: `usbser` does not say what went out before error 121 (seen in a trial before this
  library).
- `port_tool`: runs on Windows with COM names; `list` uses `list_ports`; `listen` shows the octets without marks where
  marking is refused, and says so; `pair` says when `write` had waited for the line before `close`.
- CI translates the example for Windows on Linux, and checks, tests and builds on Windows; the program is kept as the
  artifact `port_tool-windows`.

### What you may have to change

- A program that uses ports or `list` is now refused when it is translated for macOS, which was never supported;
  before, it was translated with the numbers of Linux.

## 0.2.0

More of what a serial port can do. Pre-alpha, Linux only. Tested on x86-64 with the same CH343 and CH340 RS-485 adapters
as 0.1.0; what they showed and what not is in [docs/concept.md](docs/concept.md). The names of 0.1.0 are unchanged.

- Control lines: `Port.set_rts` and `Port.set_dtr` set one of the two and leave the other; `Port.input_lines` reads
  CTS, DSR, DCD and RI as `InputLines`.
- `Port.input_waiting` and `Port.output_waiting` tell how many octets wait to be read and to be sent. With the second
  a program can watch the output get less and decide itself when to stop waiting. It usually misses what the adapter
  still holds, and how exact it is depends on the driver. Linux counts at most 4095 octets of input.
- Flow control: `Settings.flow` with `FlowControl.None` (the default, as before), `.RtsCts` and `.XonXoff`. With it the
  other end can stop the line: `write` then waits up to its time limit, `drain` can wait forever and `close` with
  output waiting until the kernel gives up, usually after 30 s. XON/XOFF takes the octets 0x11 and 0x13 out of what
  arrives: for text, not for binary protocols. A driver may take the setting and ignore it: a CH343 and a CH340 went on
  sending after a 0x13, and the CH340 with `.RtsCts` while CTS was off.
- `Port.set_break` starts and ends a break. Starting one waits until the driver has sent its output, with no time
  limit of the caller. It holds the line until it is ended, and one during output may destroy characters: `drain`
  first. Some drivers accept a break and do nothing.
- RS-485 mode of the kernel: `Rs485`, `Port.set_rs485` and `Port.rs485`, for ports built into a computer whose RTS
  switches the transceiver. Turning it on keeps the bus termination that the driver reports; turning it off and on
  again may lose it. The mode stays on after `close`, and while it is on `set_rts` and `set_dtr` do not reach the
  driver (read in the source of Linux 6.12). Not tried on hardware with the mode.
- `Parity.Mark`, `Parity.Space`, `DataBits.Five` and `DataBits.Six`. With five data bits many UARTs send 1.5 stop bits
  for `StopBits.Two`; `bits_per_character` counts 2.
- `Settings.line_errors` with `LineErrors.Marked`: the kernel marks characters with a wrong parity or frame and breaks,
  and `MarkDecoder` takes the marks apart into good octets and `BadOctet`s. An adapter that does not report an error
  gives no mark (a CH343 and a CH340 reported no wrong parity, no wrong frame and no break).
- `Settings.hang_up_on_close` lowers DTR and RTS when the port is closed (off by default). With `false`, a driver that
  keeps HUPCL is not reported.
- The list of ports has the USB vendor and product number of an adapter (`PortInfo.vendor_id`, `PortInfo.product_id`).
- `port_tool`: new command `lines`; `listen` marks errors and breaks; `listen` and `loop` take `rtscts` or `xonxoff`
  after the format; formats with 5 and 6 data bits and M and S parity; `list` prints the USB numbers.

### What you may have to change

- `Error` has a new variant, `Unsupported`, for what the driver or the port cannot do. A `match` that names every
  variant needs an arm for it.
- `Setting` has `FlowControl`, `Rs485`, `LineErrors` and `HangUpOnClose`, `Parity` has `Mark` and `Space`, `DataBits`
  has `Five` and `Six`: a `match` over one of them that names every variant needs new arms.
- `Settings` and `PortInfo` have new fields with defaults, so struct literals still compile. A pattern that takes one
  of them apart without `..` needs the new fields.

## 0.1.0

The first version. Pre-alpha, Linux only. Tested on x86-64 with a CH343 (`cdc_acm`) and a CH340 (`ch341`) RS-485
adapter joined to each other, up to 115200 baud; not on arm64, other adapters or a long line, and not on a plant.

- Open a serial port for one owner, set speed (any number), data bits, parity and stop bits, change and close it.
- Read and write with a time limit, `drain`, `discard_input`, `discard_output`.
- `close` waits until the output is sent; `discard_output` shortens that with `cdc_acm`, not with `ch341`.
- The settings are read back; one the driver did not take is `Error.Refused`.
- Errors as values (`serial.Error`).
- List the ports of the computer, with the names of USB adapters and their `/dev/serial/by-id` path.
- Settings of a line and how long octets take on it.
- Example program `port_tool` with `list`, `listen`, `loop` and `pair`, the test of two joined adapters.
- README whose code is compiled and checked by the tests; CI.
