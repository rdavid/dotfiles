# vi: lbr noet sw=2 ts=2 tw=79 wrap
# SPDX-FileCopyrightText: 2016-2026 David Rabkin
# SPDX-License-Identifier: 0BSD
#
# Configures interactive Zsh sessions with oh-my-zsh, the shared aliases and
# functions, and tmux.
#
# ShellCheck lacks a zsh mode, so the file is checked as sh:
#  shellcheck shell=sh

# Sets the pager, editor, history, and other shell defaults.
export \
	BAT_PAGER=less \
	BAT_THEME=zenburn \
	DISABLE_AUTO_TITLE=true \
	EDITOR=vim \
	HIST_STAMPS=%Y%m%d-%H:%M:%S \
	HISTCONTROL=ignoredups \
	HISTIGNORE=install \
	PAGER=most \
	RUBYOPT=-W0 \
	VISUAL=vim

# Points to the oh-my-zsh installation and selects its theme.
export \
	ZSH="$HOME"/.oh-my-zsh \
	ZSH_THEME=minimal

# Sets how often oh-my-zsh auto-updates, in days.
export UPDATE_ZSH_DAYS=30

# Displays red dots while waiting for completion.
export COMPLETION_WAITING_DOTS=true

# Tells GnuPG which terminal to use for passphrase prompts.
GPG_TTY="$(tty)"
export GPG_TTY

# Lets cd fall back to ~ when the path does not exist in the current
# directory. Typing 'cd src/bin' from outside ~ still reaches ~/src/bin.
export CDPATH=:~

# Loads the listed oh-my-zsh plugins from ~/.oh-my-zsh/plugins and
# ~/.oh-my-zsh/custom/plugins. Too many plugins slow down shell startup.
# Arrays are undefined and oh-my-zsh reads the variable:
#  shellcheck disable=SC3030,SC2034
plugins=(
	brew catimg colored-man-pages colorize common-aliases docker docker-compose
	gem gh git git-extras git-flow golang history macos pip python rsync
	ruby sudo tmux vi-mode web-search yarn z
)
autoload zmv

# Defines the path to the optional gitstatus prompt script.
GSP="$ZSH"/custom/plugins/gitstatus/gitstatus.prompt.zsh

# Loads the gitstatus prompt when present. The script is not followed:
#  shellcheck disable=SC1090
[ -f "$GSP" ] && {
	. "$GSP"

	# Expressions do not expand in single quotes, which is intended:
	#  shellcheck disable=SC2016
	export RPROMPT='$GITSTATUS_PROMPT'
}
unset GSP

# Builds the search path. The GNU grep directory comes before /usr/bin so its
# tools take precedence.
PATH="\
$HOME/.cargo/bin:\
$HOME/.deno/bin:\
$HOME/.local/bin:\
$HOME/bin:\
/snap/bin:\
/usr/local/opt/grep/libexec/gnubin:\
/usr/local/opt/ruby/bin:\
/opt/homebrew/opt/ruby/bin:\
/usr/local/bin:\
/usr/local/sbin:\
/usr/local/go/bin:\
/opt/homebrew/bin:\
/opt/homebrew/opt/grep/libexec/gnubin:\
/opt/local/bin:\
/usr/sbin:\
/usr/bin:\
/sbin:\
/bin\
"
command -v gem >/dev/null 2>&1 && PATH=$(gem environment gemdir)/bin:$PATH
command -v go >/dev/null 2>&1 && PATH=$PATH:$(go env GOPATH)/bin
export PATH

# Sources oh-my-zsh, z, the functions, and the aliases. The sourced files are
# not followed:
#  shellcheck disable=SC1090
for FLE in \
	"$ZSH"/oh-my-zsh.sh \
	"$HOME"/dotfiles/app/z.sh \
	"$HOME"/dotfiles/functions \
	"$HOME"/dotfiles/aliases; do
	. "$FLE"
done
unset FLE

# Applies the OS-specific display, locale, search path, and fzf location.
case $(uname -a) in
*Microsoft*)
	unsetopt BG_NICE
	;;
*)
	# OSTYPE is undefined:
	#  shellcheck disable=SC3028
	case "$OSTYPE" in
	darwin*)
		export DISPLAY=:0 \
			LANG=en_US.UTF-8 \
			LC_ALL=en_US.UTF-8 \
			PATH="$PATH":/Library/TeX/texbin
		if [ -d /usr/local/opt/fzf/shell ]; then
			export FZF_PATH=/usr/local/opt/fzf/shell
			PATH="$PATH":/usr/local/opt/fzf/bin
		elif [ -d /opt/homebrew/opt/fzf/shell ]; then
			export FZF_PATH=/opt/homebrew/opt/fzf/shell
			PATH="$PATH":/opt/homebrew/opt/fzf/bin
		else
			printf >&2 'Unable to find FZF_PATH for Darwin.\n'
		fi
		;;
	linux*)
		export DISPLAY=:0 \
			INFOPATH=/home/linuxbrew/.linuxbrew/share/info:"$INFOPATH" \
			LANG=en_US.UTF-8 \
			LC_ALL=en_US.UTF-8 \
			MANPATH=/home/linuxbrew/.linuxbrew/share/man:"$MANPATH" \
			PATH=/home/linuxbrew/.linuxbrew/bin:"$PATH"
		if [ -f /etc/redhat-release ]; then
			export FZF_PATH=/usr/share/fzf/shell
			PATH="$PATH":/usr/share/fzf/bin
		elif [ -f /etc/arch-release ]; then
			export FZF_PATH=/usr/share/fzf
			PATH="$PATH":/usr/share/fzf/bin
		else
			export FZF_PATH=/usr/share/doc/fzf/examples
			PATH="$PATH":/usr/share/doc/fzf/bin
		fi
		;;
	freebsd*)
		export FZF_PATH=/usr/local/share/examples/fzf/shell
		PATH="$PATH":/usr/local/share/examples/fzf/bin
		;;
	openbsd*)
		export DISPLAY=:0 \
			FZF_PATH=/usr/local/share/examples/fzf/shell \
			LANG=en_US.UTF-8 \
			LC_ALL=en_US.UTF-8
		alias ls='gls --color'
		PATH="$PATH":/usr/local/share/examples/fzf/bin
		;;
	msys*) ;;
	*)
		printf >&2 'Unknown OS: %s.\n' "$OSTYPE"
		;;
	esac
	;;
esac

# Enables vi editing on the command line.
bindkey -v

# Starts X if installed.
[ -z "$DISPLAY" ] &&
	[ "${XDG_VTNR:-0}" -eq 1 ] &&
	command -v startx >/dev/null 2>&1 &&
	exec startx

# Starts tmux. Prints the MOTD when already inside a tmux session.
if [ "$TERM" != screen ] &&
	[ -z "$TMUX" ] &&
	! tmux has-session -t main 2>/dev/null; then
	tmuxp load ~/dotfiles/tmux/plugins/tmuxp/main.yaml
else
	MTD=/etc/motd.tcl
	if [ -f $MTD ]; then
		$MTD
	fi
	unset MTD
fi

# Loads the fzf key bindings when present. The file is not followed:
#  shellcheck disable=SC1090
[ -f ~/.fzf.zsh ] && . ~/.fzf.zsh

# Loads the thefuck alias when installed.
command -v thefuck >/dev/null 2>&1 && eval "$(thefuck --alias)"
