# Changelog

## Unreleased

For 0.1.0. Linux only; tested on x86-64 with a CH343 (`cdc_acm`) and a CH340 (`ch341`) adapter, up to 115200 baud;
not on arm64, other adapters or a long line.

- Open a serial port for one owner, set speed (any number), data bits, parity and stop bits, change and close it.
- Read and write with a time limit, `drain`, `discard_input`, `discard_output`.
- `close` waits until the output is sent; `discard_output` does not work with USB serial drivers such as `ch341`.
- The settings are read back; one the driver did not take is `Error.Refused`.
- Errors as values (`serial.Error`).
- List the ports of the computer, with the names of USB adapters and their `/dev/serial/by-id` path.
- Settings of a line and how long octets take on it.
- Example program `port_tool` with `list`, `listen`, `loop` and `pair`, the test of two joined adapters.
- README whose code is compiled and checked by the tests; CI.
