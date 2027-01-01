# The Claude Code plugin

The protocol is in `../core/` and `../extensions/`. This directory, `../bin/`, and
`../hooks/` are a Claude Code plugin that brings it, with your host profile, into a
session. The protocol does not depend on them.

## Set up

1. Install the plugin (Claude Code 2.1.275 or later):

   ```
   /plugin install foresay --marketplace PsychQuantAgent/foresay
   ```

2. Write your profile to `~/.claude/foresay/host-profile.yaml` (it may be a symbolic
   link; with `CLAUDE_CONFIG_DIR` set, `foresay/` is in that directory, here and in step 3).
   Start from [the example](../extensions/claude-code/example-profile.yaml); the
   format is in [`../core/host-profile.md`](../core/host-profile.md).

3. Add to `~/.claude/CLAUDE.md`:

   ```
   Before an act that cannot be undone, show it and wait for a yes. Without the text
   imported below there is no exception to this.

   @~/.claude/foresay/foresay.md
   ```

   The first two lines matter: they still hold when the file is gone.

To uninstall, delete `~/.claude/foresay/foresay.md` as well. Without the plugin nothing
updates that file. It tells Claude to run `foresay-profile` before relying on the
profile, and that command is gone with the plugin, but do not count on it.

The validator is built from source once per version, in the background, which takes a
minute or two, needs Swift 6, and downloads one package,
[Yams](https://github.com/jpsim/Yams). On macOS it comes with Xcode or its command line
tools; for Linux see [swift.org/install](https://www.swift.org/install/). Until it is
built, nothing of the profile is in effect. If it could not be built, each session says
so; afterwards run `foresay-profile build`. The validators are in
`~/.claude/foresay/validators/`, and those of versions not used for 30 days are removed.

## What it does

At the start of a session a hook writes `~/.claude/foresay/foresay.md`: the
[digest](digest.md) of the protocol, and the grants of your profile. If the profile is
missing or not valid, or the validator is not there, the file says that nothing of the
profile is in effect. If the file cannot be written, it is removed, and the session is
told.

`foresay-profile`, which the plugin puts on the path of the Bash tool, validates the
profile again and prints it. The file tells Claude to run it before relying on the
profile, so that something you withdrew in the meantime is not used.

## Limits

- The plugin tells Claude what the rules are. It does not stop an act. For that, use
  Claude Code's own permission rules.
- The built-in Explore and Plan agents start without `CLAUDE.md`, so they see neither
  the profile nor the two lines. They are meant for reading.
- It cannot tell whether you approved an entry of the profile. Look at the file.
