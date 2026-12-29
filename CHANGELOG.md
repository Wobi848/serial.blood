# Changelog

## Unreleased

For 0.1.0. Linux only; tested on pseudo-terminals, not yet on a serial adapter.

- Open a serial port for one owner, set speed (any number), data bits, parity and stop bits, change and close it.
- Read and write with a time limit, `drain`, `discard_input`.
- The settings are read back; one the driver did not take is `Error.Refused`.
- Errors as values (`serial.Error`).
- List the ports of the computer, with the names of USB adapters and their `/dev/serial/by-id` path.
- Settings of a line and how long octets take on it.
- Example program `port_tool` with `list`, `listen`, `loop` and `pair`, the test of two joined adapters.
- README whose code is compiled and checked by the tests; CI.
