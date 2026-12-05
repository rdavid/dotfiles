#!/usr/bin/env ruby
# frozen_string_literal: true

# vi: et lbr sw=2 ts=2 tw=79 wrap
# SPDX-FileCopyrightText: 2018-2026 David Rabkin
# SPDX-License-Identifier: 0BSD
#
# Prints a country symbol based on the public IP.

require 'English'
require 'json'
require 'rubygems'

# Runs curl silently with a 1-second timeout.
str = `curl --max-time 1 --silent ipinfo.io`
if !$CHILD_STATUS.success? || str.include?('timed out')
  print 'no'
  exit
end

# Extracts the country code.
begin
  val = JSON.parse(str).fetch('country').downcase
rescue JSON::ParserError, KeyError, NoMethodError
  print 'no'
  exit
end

case val
when 'us'
  val = ''
when 'il'
  val = ''
when 'ge', 'fr'
  val = ''
when 'gb', 'uk'
  val = ''
when 'ru'
  val = ''
end
print val
