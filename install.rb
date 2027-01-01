#!/usr/bin/env ruby
# frozen_string_literal: true

# vi: et lbr sw=2 ts=2 tw=79 wrap
# SPDX-FileCopyrightText: 2017-2027 David Rabkin
# SPDX-License-Identifier: 0BSD
#
# Symlinks selected dotfiles from ~/dotfiles into the home directory and
# installs the required packages.
#
# Requires --xorg or --no-xorg. The --xorg option also requires --pass, the
# password of the binary archive. For example, on macOS:
#  install.rb --no-xorg --pass pass

require 'English'
require 'git'
require 'fileutils'
require 'optparse'
require 'os'

# Parses and validates the command-line options.
class Configuration
  DIC = [
    ['-g', '--[no-]xorg', 'Install the Xorg packages.', :xorg],
    ['-p', '--pass pass', 'Password for the binary archive.', :pass]
  ].freeze

  def initialize
    ARGV << '-h' if ARGV.empty?
    @options = {}
    OptionParser.new do |o|
      o.banner = 'Usage: install.rb [options]'
      DIC.each { |f, p, d, k| o.on(f, p, d) { |i| @options[k] = i } }
    end.parse!
    raise 'The --[no-]xorg option is required' if xorg?.nil?
    raise 'The --pass option is required with --xorg' if xorg? && pass.nil?
  end

  def xorg?
    @options[:xorg]
  end

  def pass
    @options[:pass]
  end
end

# Holds the settings shared by every supported OS.
class OS
  attr_reader :type, :test, :inst, :prec, :post, :pkgs, :dotf, :conf, :sudo

  # Sets up the package list, the files and directories to symlink in the home
  # directory and in ~/.config. The package list excludes Xorg packages.
  def initialize(cfg)
    @type = +''
    @test = +''
    @inst = +''
    @post = +''
    @prec = +''
    @sudo = +''

    @pkgs = %w[
      atop bat base64 bfs boxes cairo checkmake cmake cmatrix cmus cowsay
      cppcheck curl ctags dos2unix eza f3 fdupes ffmpeg figlet fortune fzf gawk
      git-delta gnupg goredo hadolint handbrake htop imagemagick jq lazydocker
      lazygit librsync-dev lynx mkvtoolnix mosh most ncdu neofetch nnn node npm
      pinentry python3 python-is-python3 qrencode ripgrep ruby-dev shellcheck
      shfmt syncthing thefuck tmux tree vifm vim vivid wget zsh
      zsh-syntax-highlighting yamllint yq
    ]

    @dotf = %w[
      bash_profile bashrc fzf.bash fzf.zsh gitconfig oh-my-zsh tmux.conf tmux
      vim vimrc zshrc
    ]

    @conf = %w[mc vifm]

    unpack(cfg.pass) unless cfg.pass.nil?
    xconfigure if cfg.xorg?
  end

  private

  # Unpacks the encrypted binary archive, merges its shell history into the
  # current one, and installs kitty. Runs only when a password is given.
  def unpack(pass)
    @prec << %(
      rm -rf ~/dotfiles/bin
      openssl enc -d -aes-256-cbc -pbkdf2 -iter 600000 \
        -pass pass:#{pass} -in ~/dotfiles/vol |
        tar -xf - -C ~/dotfiles
      SRC="$HOME/dotfiles/bin/zsh_history"
      HST="$HOME/.zsh_history"
      TMP=/tmp/merged.tmp
      if [ -f "$HST" ]; then
        ~/dotfiles/app/merge_history.sh "$SRC" "$HST" > "$TMP"
        cp -f "$TMP" "$HST" && rm -f "$TMP"
      else
        cp "$SRC" "$HST"
      fi
      curl --location https://sw.kovidgoyal.net/kitty/installer.sh |
        sh /dev/stdin installer=version-0.35.2
    )
  end

  # Extends the package list with Xorg-related packages.
  def xconfigure
    @prec << %(
      mkdir -p ~/.fonts
      for f in inconsolata-g.otf pragmatapro.ttf; do
        if [ ! -e ~/.fonts/$f ]; then
          ln -s ~/dotfiles/bin/$f ~/.fonts
        fi
      done
      fc-cache --force --verbose
    )

    (@pkgs << %w[
      acpi feh blueman firefox font-awesome google-chrome i3 i3blocks
      i3lock keepassxc lm_sensors mpv network-manager-applet okular
      sublime-text visual-studio-code xautolock xkill xmodmap xrdp xrandr
    ]).flatten!
    (@dotf << %w[i3 xinitrc]).flatten!
  end
end

# Defines the macOS package names and commands.
module MacOS
  DIC = {
    atop: '',
    goredo: 'rdavid/tap/goredo'
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        aerial appcleaner claude-code coreutils disk-inventory-x dropbox docker
        feh firefox gpg-suite hadolint ilya-birman-typography-layout iterm2
        google-chrome keepassxc keepingyouawake launchbar librsync linearmouse
        lolcat meetingbar microsoft-remote-desktop mpv nmap nvalt plex plexamp
        podman poppler pygments spectacle spotify sublime-text telegram tmuxp
        typos-cli vanilla virtualbox visual-studio-code watch whatsapp
        wifi-explorer xquartz
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.prec(mod)
    mod.prec << %(
      for f in inconsolata-g.otf pragmatapro.ttf; do
        if [ ! -e ~/Library/Fonts/$f ]; then
          cp ~/dotfiles/bin/$f ~/Library/Fonts/
        fi
      done
      export HOMEBREW_CASK_OPTS="--appdir=/Applications"
      if command -v brew >/dev/null 2>&1; then
        echo 'Homebrew already installed.'
      else
        srv=https://raw.githubusercontent.com/Homebrew/install/HEAD
        link=$srv/install.sh
        /bin/bash -c "$(
          curl \
            --fail \
            --location \
            --show-error \
            --silent \
            $link
        )"
        export PATH=/opt/homebrew/bin:"$PATH"
      fi
      brew update
      brew upgrade --greedy
      brew autoremove
      brew cleanup --prune=all
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.sudo << 'sudo'
    mod.type << 'MacOS'
    mod.test << %(
      brew ls --versions %s >/dev/null 2>&1|| \
        brew list --cask --versions %s >/dev/null 2>&1
    )
    mod.inst << 'brew install %s || brew install --cask %s'
  end
end

# Defines the FreeBSD package names and commands.
module FreeBSD
  DIC = {
    fortune: 'fortune-mod-freebsd-classic',
    imagemagick: 'imagemagick7',
    qrencode: 'py36-qrcode',
    shellcheck: 'hs-ShellCheck',
    yamllint: 'py36-yamllint'
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        py36-pip py36-setuptools rubygem-lolcat unzip zip
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.prec(mod)
    mod.prec << %(
      sudo freebsd-update fetch install
      sudo pkg update
      sudo pkg upgrade --yes
      sudo portsnap fetch update
      sudo pkg clean --all --yes
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.sudo << 'sudo'
    mod.inst << 'sudo pkg install --yes %s'
    mod.test << 'pkg info %s >/dev/null 2>&1'
  end
end

# Defines the OpenBSD package names and commands.
module OpenBSD
  DIC = {
    bat: '',
    f3: '',
    fortune: '',
    i3blocks: '',
    'google-chrome': 'chromium',
    handbrake: '',
    imagemagick: 'ImageMagick',
    'sublime-text': '',
    'visual-studio-code': '',
    'zsh-syntax-highlighting': ''
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        coreutils py-pip terminator
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.prec(mod)
    mod.prec << %(
      ln -fs ~/.xinitrc ~/.xsession
      doas rcctl enable xenodm
      cd ~ && git clone https://github.com/tghelew/i3blocks
      cd i3blocks && doas pkg_add gmake
      gmake clean all
      doas gmake install
      cd .. && rm -rf ~/i3blocks
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.sudo << 'doas'
    mod.type << 'OpenBSD'
    mod.conf << 'terminator'
    mod.inst << 'doas pkg_add %s'
    mod.test << 'which %s >/dev/null 2>&1'
  end
end

# Defines the Arch Linux package names and commands.
module Arch
  DIC = {
    base64: '',
    fortune: 'fortune-mod',
    'font-awesome': 'ttf-font-awesome',
    handbrake: '',
    shellcheck: '',
    'sublime-text': 'sublime-text-dev',
    'visual-studio-code': 'visual-studio-code-bin'
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        alsa-utils lolcat python-pip
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.prec(mod)
    mod.prec << %(
      if ! command -v yay >/dev/null 2>&1; then
        sudo pacman --noconfirm --refresh --sync base-devel
        git clone https://aur.archlinux.org/yay.git /tmp/yay
        cd /tmp/yay
        makepkg --install --noconfirm --syncdeps
        cd -
      fi
      yay --aur --noconfirm --refresh --sync --sysupgrade --sysupgrade
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.type << 'Arch'
    mod.inst << 'yay --noconfirm --refresh --sync %s'
    mod.test << 'yay --query --search %s >/dev/null 2>&1'
  end
end

# Defines the Debian Linux package names and commands.
module Debian
  DIC = {
    bat: '',
    base64: '',
    cairo: 'libcairo2-dev',
    'font-awesome': 'fonts-font-awesome',
    'git-delta': '',
    lazydocker: '',
    lazygit: '',
    node: 'nodejs',
    vivid: '',
    yq: ''
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        apcalc byobu libcurl4-openssl-dev libgirepository1.0-dev libssl-dev
        lolcat python3-pip net-tools
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.prec(mod)
    mod.prec << %(
      sudo apt-get --assume-yes update
      sudo apt-get --assume-yes dist-upgrade
      sudo apt --assume-yes autoremove
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.sudo << 'sudo'
    mod.type << 'Debian'
    mod.inst << 'sudo apt-get --assume-yes install %s'
    mod.test << 'dpkg --list %s >/dev/null 2>&1'
  end
end

# Defines the Red Hat Linux package names and commands.
module RedHat
  DIC = {
    base64: '',
    cairo: 'cairo-devel',
    'font-awesome': 'fontawesome-fonts',
    fortune: 'fortune-mod',
    'google-chrome': 'google-chrome-stable',
    goredo: '',
    imagemagick: 'GraphicsMagick',
    lolcat: '',
    mosh: '',
    most: '',
    ncdu: '',
    neofetch: '',
    nnn: '',
    'python-is-python3': '',
    shellcheck: '',
    syncthing: '',
    'visual-studio-code': 'code',
    vivid: ''
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        librsync-devel lolcat python3-devel util-linux-user
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.rpmfusion(mod)
    mod.prec << %(
      if ! dnf list installed | grep rpmfusion-free >/dev/null; then
        url=https://download1.rpmfusion.org
        ver=$(rpm --eval %fedora)
        sudo dnf --assumeyes install \
          "$url/free/fedora/rpmfusion-free-release-$ver.noarch.rpm"
        sudo dnf --assumeyes install \
          "$url/nonfree/fedora/rpmfusion-nonfree-release-$ver.noarch.rpm"
      fi
    )
  end

  def self.repositories(mod)
    mod.prec << %(
      if ! dnf list installed |
        grep fedora-workstation-repositories >/dev/null; then
        sudo dnf --assumeyes install fedora-workstation-repositories
        sudo dnf config-manager --set-enabled google-chrome
      fi
      if ! dnf repolist enabled | grep sublime-text >/dev/null; then
        srv=https://download.sublimetext.com
        sudo rpm --import --verbose $srv/sublimehq-rpm-pub.gpg
        sudo dnf config-manager \
          --add-repo $srv/rpm/stable/x86_64/sublime-text.repo
      fi
    )
  end

  def self.lazy(mod)
    mod.prec << %(
      if ! dnf list installed | grep lazygit >/dev/null; then
        dnf --assumeyes copr enable atim/lazygit
      fi
      if ! dnf list installed | grep lazydocker >/dev/null; then
        dnf --assumeyes copr enable atim/lazydocker
      fi
    )
  end

  def self.prec(mod)
    rpmfusion(mod)
    repositories(mod)
    lazy(mod)
    mod.prec << %(
      dnf --assumeyes check-update
      sudo dnf --assumeyes upgrade --refresh
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.sudo << 'sudo'
    mod.type << 'RedHat'
    mod.inst << 'sudo dnf --assumeyes install %s'
    mod.test << 'dnf list installed | grep %s >/dev/null 2>&1'
  end
end

# Defines the Alpine Linux package names and commands.
module Alpine
  DIC = {
    base64: 'coreutils',
    bat: '',
    cmatrix: '',
    cowsay: '',
    f3: '',
    handbrake: '',
    most: '',
    node: 'nodejs',
    npm: 'nodejs-npm',
    nnn: '',
    'zsh-syntax-highlighting': ''
  }.freeze

  def self.pkgs(mod)
    (
      mod.pkgs << %w[
        linux-headers musl-dev python-dev py-pip
      ]
    ).flatten!
     .map! { |i| DIC[i.to_sym].nil? ? i : DIC[i.to_sym] }
  end

  def self.prec(mod)
    mod.prec << %(
      sudo apk update
      sudo apk upgrade
    )
  end

  def self.extended(mod)
    pkgs(mod)
    prec(mod)
    mod.sudo << 'sudo'
    mod.type << 'Alpine'
    mod.inst << 'sudo apk add %s'
    mod.test << 'apk info --installed %s >/dev/null 2>&1'
  end
end

# Detects the running OS and returns the matching module.
class CurrentOS
  ARCH = ['/etc/arch-release', '/etc/artix-release'].freeze
  def self.get
    return MacOS if OS.mac?
    return FreeBSD if OS.freebsd?
    return OpenBSD if OS.host_os.include?('openbsd')
    return Arch if OS.linux? && ARCH.detect { |i| File.file?(i) }
    return Debian if OS.linux? && File.file?('/etc/debian_version')
    return RedHat if OS.linux? && File.file?('/etc/redhat-release')
    return Alpine if OS.linux? && File.file?('/etc/alpine-release')

    raise 'Current OS is not supported.'
  end
end

# Performs the installation on the current OS.
class Installer
  def initialize
    @os = OS.new(Configuration.new).extend(CurrentOS.get)
    @ndir = File.join(Dir.home, 'dotfiles')
    @odir = File.join(Dir.home, 'dotfiles-old')
  end

  # Runs the whole installation. Sorts the packages before rejecting empty ones
  # since reject! returns nil when nothing is removed. Runs the pre-install
  # commands, then installs missing packages. Moves existing dotfiles from the
  # home directory into ~/dotfiles-old and symlinks the selected files from
  # ~/dotfiles. Does the same for the ~/.config entries, creating ~/.config
  # first to prevent an mc link error. Runs the post-install commands. Sets
  # the default shell to zsh unless it already is. Clones repositories from
  # GitHub. Installs Python packages, where rdiff_backup depends on wheel and
  # speedtest-cli depends on matplotlib, then updates all of them. Installs
  # and updates Ruby and NodeJS packages. Exceeds the size and complexity
  # limits:
  #  rubocop:disable Metrics/AbcSize, Metrics/CyclomaticComplexity
  #  rubocop:disable Metrics/MethodLength, Metrics/PerceivedComplexity
  def do
    @os.pkgs.sort!.reject!(&:empty?)
    puts("Hello #{@os.type}: #{@os.pkgs}: #{@os.dotf}: #{@os.conf}.")

    system(@os.prec) unless @os.prec.empty?

    @os.pkgs.each do |p|
      system(@os.test.gsub('%s', p))

      if $CHILD_STATUS.exitstatus.positive?
        puts("Install: #{p}.")
        system(@os.inst.gsub('%s', p))
      else
        puts("#{p} is already installed.")
      end
    end

    FileUtils.mkdir_p(@odir)

    @os.dotf.each do |f|
      src = File.join(Dir.home, ".#{f}")
      dst = File.join(@odir, ".#{f}")
      if File.exist?(src) && !File.symlink?(src)
        puts("mv #{src}->#{dst}.")
        FileUtils.mv(src, dst)
      end
      FileUtils.ln_s(File.join(@ndir, f), src, force: true)
    end

    FileUtils.mkdir_p(File.join(Dir.home, '.config'))

    FileUtils.mkdir_p(File.join(@odir, '.config'))
    @os.conf.each do |f|
      src = File.join(Dir.home, '.config', f)
      dst = File.join(@odir, '.config', f)
      if File.exist?(src) && !File.symlink?(src)
        puts("mv #{src}->#{dst}.")
        FileUtils.mv(src, dst)
      end
      FileUtils.ln_s(File.join(@ndir, f), src, force: true)
    end
    system(@os.post) unless @os.post.empty?

    sh = ENV.fetch('SHELL', nil)
    unless sh.eql? `which zsh`.strip
      system('chsh -s $(command -v zsh)')
      rc = $CHILD_STATUS.exitstatus
      puts("Unable to switch #{sh} to zsh.") if rc.positive?
    end

    [
      {
        src: 'https://github.com/w0rp/ale.git',
        dst: File.join(@ndir, 'vim', 'pack', 'git-plugins', 'start', 'ale')
      },
      {
        src: 'https://github.com/vivien/i3blocks-contrib',
        dst: File.join(@ndir, 'i3blocks-contrib')
      },
      {
        src: 'https://github.com/robbyrussell/oh-my-zsh',
        dst: File.join(@ndir, 'oh-my-zsh')
      },
      {
        src: 'https://github.com/vim-syntastic/syntastic',
        dst: File.join(@ndir, 'vim', 'bundle', 'syntastic')
      },
      {
        src: 'https://github.com/romkatv/gitstatus.git',
        dst: File.join(@ndir, 'oh-my-zsh', 'custom', 'plugins', 'gitstatus')
      }
    ].each do |i|
      Git.clone(i[:src], i[:dst]) unless Dir.exist?(i[:dst])
    end
    sudo = @os.sudo

    %w[
      configobj click glances matplotlib pss pyotp pyperclip rdiff_backup s_tui
      speedtest-cli tmuxp wheel yt-dlp
    ].each do |p|
      chk = "python3 -c \"help('modules');\" | grep #{p} | wc -l | xargs"
      next if `#{chk}`.strip.eql? '1'

      system("pip3 install --break-system-packages --user #{p}")
      puts("Unable to install #{p}.") if $CHILD_STATUS.exitstatus.positive?
    end

    chk = 'pip3 list --exclude-editable --format=freeze --outdated --user'
    outdated = `#{chk} 2>/dev/null`
               .lines.map { |l| l.split('==').first.strip }.reject(&:empty?)

    outdated.each do |pkg|
      system('pip3', 'install', '--break-system-packages', '--upgrade',
             '--user', pkg)
      puts("Unable to update #{pkg}.") if $CHILD_STATUS.exitstatus.positive?
    end

    %w[
      pry pry-doc renamr rubocop rubygems-update transcode
    ].each do |p|
      chk = "gem list -i #{p}"
      next if `#{chk}`.strip.eql? 'true'

      system("#{sudo} gem install #{p}")
      puts("Unable to install #{p}.") if $CHILD_STATUS.exitstatus.positive?
    end
    system("#{sudo} gem update")
    puts('Unable to update gems.') if $CHILD_STATUS.exitstatus.positive?

    %w[
      gtop
    ].each do |p|
      system("npm list -g #{p}")
      next if $CHILD_STATUS.exitstatus.zero?

      system("#{sudo} npm install #{p}")
      puts("Unable to install #{p}.") if $CHILD_STATUS.exitstatus.positive?
    end
    system("#{sudo} npm update")
    puts('Unable to update NodeJS.') if $CHILD_STATUS.exitstatus.positive?
    puts('Bye-bye.')
  end
  #  rubocop:enable Metrics/AbcSize, Metrics/CyclomaticComplexity
  #  rubocop:enable Metrics/MethodLength, Metrics/PerceivedComplexity
end

Installer.new.do
