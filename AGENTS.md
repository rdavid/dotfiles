# Guidelines

`dotfiles` maintains a set of shell, editor, and desktop settings.
`install` prepares Ruby and hands over to `install.rb`, which symlinks the
configuration files into the home directory and installs packages on macOS,
Linux, and the BSDs.
Read the shared rules at
https://raw.githubusercontent.com/rdavid/prompt/master/README.txt
before starting any task, unless they are already loaded.

## Structure

Shell configuration lives at the repository root: `aliases`, `bash_profile`,
`bashrc`, `functions`, `fzf.bash`, `fzf.zsh`, `xinitrc`, and `zshrc`.
`gitconfig`, `tmux.conf`, and `vimrc` sit beside them.
`app/` contains helper scripts such as `lock`, `merge_history.sh`, small
Python utilities, and the third-party `z.sh`.
Per-tool configuration sits in `i3/`, `kitty/`, `mc/`, `terminator/`,
`tmux/`, `vifm/`, and `vim/`.
`pic/` holds the desktop wallpaper that `i3/config` sets.
Treat `.redo/` as build metadata, not hand-edited source.
`vol` is an encrypted archive of binary and personal data that extracts to
the gitignored `bin/`.
Never commit that data anywhere else.

## Build

Targets live in `*.do` files, which `redo` (or `goredo`) executes directly.

- `redo all`: run the default target, which runs `lint`.
- `redo clean`: remove the target outputs.
- `redo lint`: run every linter that `lint.do` lists through shellbase's
  `cmd_runif`, which skips a missing tool rather than failing the build.
  CI runs the same checks in dedicated workflows.
- `./install --no-xorg`: install without the desktop packages.
  Add `--pass <pass>` to decrypt `vol`.
  `--xorg` adds the desktop packages and requires `--pass`.

## Style

Allow Bash and zsh features only in Bash- or zsh-only files, such as
`bashrc` or `zshrc`.
Update `BASE_APP_VERSION` and the `SPDX-FileCopyrightText` year only
alongside a substantive change.
`conform` also requires a lowercase commit header spellchecked against US
English.
The repository is REUSE 3.3 compliant.
Start the copyright range of a new file at its first-commit year.
Annotate files that cannot carry headers in `REUSE.toml`: own files as
`0BSD`, third-party files with their upstream license, files without a
findable upstream license as `LicenseRef-unknown`, and `vol` as
`LicenseRef-proprietary`.
Add the matching text under `LICENSES/` for any new license identifier.
Pin actions to release tags rather than commit hashes.
Set `persist-credentials: false` on every checkout and `timeout-minutes` on
every job.
Keep permissions at `contents: read` unless a step needs more.
Apply `cancel-in-progress` only to pull requests, so pushes to `master`
always finish.
