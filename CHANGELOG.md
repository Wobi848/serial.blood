# Changelog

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
