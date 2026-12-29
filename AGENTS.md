# serial.blood

Serial ports for Blood 0.0.26 (pre-alpha), Linux, written entirely in Blood. Package and namespace `serial`, MIT.
What it does, what was decided and what comes later: `docs/concept.md`.

## Files
- `settings.blood` (public: `Settings` and times on the line), `error.blood` (public: `Error`), `termios.blood` (private: the
  settings as the kernel takes them, pure), `port.blood` (public: the system calls and `Port`), `ports.blood` (public: the list of ports)
- `*_tests.blood` beside each file; `examples/` are workspace members of their own; `docs/`

## Rules
- Everything in Blood: no C code, no outside program (`stty`, `socat`), also not in tests. A test makes its own
  pseudo-terminal through `/dev/ptmx`. Never open a real port in a test, never `/dev/ttyUSB*`, `/dev/ttyACM*` or `/dev/ttyS*`.
- `ffi` lives only in this package. No call may hang; every wait has a limit (only `drain` has none).
- Errors are values (`serial.Error`), never ready-made texts. Every top-level item and field says `pub` or `priv`.
- A new test has been seen failing before it passes. No file over 400 lines.
- Public names are not renamed or removed later: think about them now.
- Code, docs and commits in English. No AI attribution in commits.

## Blood
Do not guess the syntax: `~/.blood/toolchains/v0.0.26/share/skill/SKILL.md` and its `references/`, `blood guide <topic>` (`ffi`, `effects`,
`ownership`, `testing`), `blood map --sig 'std.x.*'`, `blood show --docs NAME`. Never build into `/tmp` (a small RAM disk); scratch files
go into `.scratch/`, which Git ignores.

## Check
`blood check && blood lint && blood test`
