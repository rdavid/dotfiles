# vi: lbr noet sw=2 ts=2 tw=79 wrap
# SPDX-FileCopyrightText: 2024-2026 David Rabkin
# SPDX-License-Identifier: 0BSD
#
# Lints the repository with whichever linters are installed, skipping the
# missing ones. Command output streams to the console through the shellbase
# loggers, while the script itself prints only OK to stdout, which redo
# captures as the target. Dash and mksh check syntax one file per
# invocation: a POSIX shell reads only its first operand as the script and
# hands any further operands to it as positional parameters, so files after
# the first would be silently skipped rather than checked. The zshrc file
# stays out of the syntax loop because it uses zsh-only constructs.
#
# Targets sh, a variable appears unused, and shellbase is not followed:
#  shellcheck disable=SC1091,SC2034 shell=sh
redo-ifchange \
	./.conform.yaml \
	./.github/*.yml \
	./.github/pages/README-docinfo.html \
	./.github/workflows/*.yml \
	./.rubocop.yml \
	./*.do \
	./*.toml \
	./AGENTS.md \
	./aliases \
	./app/* \
	./bash_profile \
	./bashrc \
	./functions \
	./fzf.bash \
	./fzf.zsh \
	./i3/*.py \
	./install \
	./install.rb \
	./README.adoc \
	./REUSE.toml \
	./tmux/plugins/tmuxp/*.yaml \
	./xinitrc \
	./zshrc
readonly \
	BASE_APP_VERSION=0.9.20261219 \
	BASE_MIN_VERSION=0.9.20260707
. base.sh
cmd_runif actionlint
cmd_runif agent-rules-lint --warnings-as-errors .
cmd_runif conform enforce --commit-ref HEAD
for f in \
	./*.do \
	./aliases \
	./app/lock \
	./app/merge_history.sh \
	./bash_profile \
	./bashrc \
	./functions \
	./fzf.bash \
	./fzf.zsh \
	./install \
	./xinitrc; do
	cmd_runif dash -n "$f"
	cmd_runif mksh -n "$f"
done
cmd_runif lychee --no-progress \
	./.github/pages/README-docinfo.html \
	./AGENTS.md \
	./README.adoc
cmd_runif reuse lint
cmd_runif rubocop
cmd_runif ruff check ./app ./i3
cmd_runif shellcheck \
	./*.do \
	./aliases \
	./app/lock \
	./app/merge_history.sh \
	./bash_profile \
	./bashrc \
	./functions \
	./fzf.bash \
	./fzf.zsh \
	./install \
	./xinitrc \
	./zshrc
cmd_runif shfmt --diff \
	./*.do \
	./aliases \
	./app/lock \
	./app/merge_history.sh \
	./bash_profile \
	./bashrc \
	./functions \
	./fzf.bash \
	./fzf.zsh \
	./install \
	./xinitrc \
	./zshrc
cmd_runif tombi lint \
	./*.toml
cmd_runif tombi format --check \
	./*.toml
cmd_runif typos
cmd_runif vale sync
cmd_runif vale ./README.adoc
cmd_runif yamllint \
	./.conform.yaml \
	./.github/*.yml \
	./.github/workflows/*.yml \
	./.rubocop.yml \
	./tmux/plugins/tmuxp/*.yaml
cmd_runif zizmor --offline ./.github/
printf OK
