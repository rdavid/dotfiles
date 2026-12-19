# vi: lbr noet sw=2 ts=2 tw=79 wrap
# SPDX-FileCopyrightText: 2019-2026 David Rabkin
# SPDX-License-Identifier: 0BSD
#
# Loads fzf completion and key bindings into Bash. Replaces the stub that the
# fzf installer generates, which pins a single Homebrew prefix, with a version
# that detects the installation. Uses the first known prefix that exists: adds
# its binaries to the path unless they are already there, loads the completion
# in interactive shells only, then loads the key bindings and stops.
#
# The file targets sh and the sourced files are not followed:
#  shellcheck disable=SC1091 shell=sh
for dir in \
	/opt/homebrew/opt/fzf \
	/usr/local/opt/fzf \
	/home/linuxbrew/.linuxbrew/opt/fzf; do
	[ -d "$dir" ] || continue
	case :$PATH: in
	*:"$dir"/bin:*) ;;
	*)
		export PATH="$PATH:$dir/bin"
		;;
	esac
	case $- in
	*i*)
		. "$dir"/shell/completion.bash 2>/dev/null
		;;
	esac
	. "$dir"/shell/key-bindings.bash
	break
done
