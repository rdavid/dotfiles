# vi: lbr noet sw=2 ts=2 tw=79 wrap
# SPDX-FileCopyrightText: 2017-2026 David Rabkin
# SPDX-License-Identifier: 0BSD
#
# Starts the X session. Places the external monitor DP-1-3 left of the laptop
# panel eDP-1 when it is connected, then hands the session over to i3.
#
# The file targets sh:
#  shellcheck shell=sh
if xrandr --query | grep -q '^DP-1-3 connected'; then
	xrandr --output DP-1-3 --auto --left-of eDP-1
fi
exec i3
