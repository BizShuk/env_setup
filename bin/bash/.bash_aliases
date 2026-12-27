#!/usr/bin/env bash

# ref: [30 Handy Bash Shell Aliases](http://www.cyberciti.biz/tips/bash-aliases-mac-centos-linux-unix.html)

# [env] Load personal secret env vars/tokens before defining aliases
if [ -f "${HOME}/.bash_local" ]; then
    # shellcheck disable=SC1090
    . "${HOME}/.bash_local"
fi

# [env] Fallback OS detection when sourced standalone without settings.sh
os="${os:-$(uname | tr '[:upper:]' '[:lower:]')}"

## System & Process Management ##
# [system] Update OS packages and manage power state (macOS / Ubuntu)
if [ "$os" = "darwin" ]; then
    alias update='brew update && brew upgrade'          # [system] Upgrade Homebrew formulae and casks
    alias shutdown_poweroff='sudo /sbin/shutdown -h now' # [system] Power off macOS immediately
else
    alias update='sudo apt-get update && sudo apt-get upgrade' # [system] Update and upgrade apt packages
    alias shutdown_poweroff='sudo /sbin/poweroff'              # [system] Power off Linux immediately
fi
alias shutdown_reboot='sudo /sbin/reboot'     # [system] Reboot machine
alias shutdown_halt='sudo /sbin/halt'         # [system] Halt system
alias shutdown='sudo /sbin/shutdown'          # [system] Invoke system shutdown

# [process] Inspect running processes, shell history, and background jobs
alias p="ps axu"     # [process] Show full process list
alias t="top"        # [process] Show top resource-consuming processes
alias h='history'    # [process] Show command history
alias j='jobs -l'    # [process] List background jobs with PIDs

# don't change /'s owner group and mod
#alias chown='chown --preserve-root'
#alias chmod='chmod --preserve-root'
#alias chgrp='chgrp --preserve-root'

## Disk & Storage ##
#   -h , for human readable
#   -s , for summary
alias disk_size="df -h"   # [disk] Show filesystem disk space usage
alias file_size="du -sh *" # [disk] Show size of each item in current directory
alias dir_size="du -sh"   # [disk] Show total size of current or target directory
if [ "$os" != "darwin" ]; then
    # [disk] List block devices excluding loop devices (snap/loop major 7)
    alias lsblk='lsblk -e 7 -o NAME,SIZE,FSTYPE,FSAVAIL,FSUSE%,LABEL,UUID,MOUNTPOINT,TRAN,MODEL'
fi

## File & Directory Listing ##
# [fs] Enable GNU dircolors when available
if [ -x /usr/bin/dircolors ]; then
    test -r ~/.dircolors && eval "$(dircolors -b ~/.dircolors)" || eval "$(dircolors -b)"
fi

#   -F = --file-type , show different with file type
#   -G = --color=auto , with color
if [ "$os" = "darwin" ]; then
    alias ls="ls -h -F -G" # [fs] Human-readable colored listing with file type indicators (macOS)
    alias ll="ls -lF"      # [fs] Long listing with file type indicators (macOS)
else
    alias ls="ls -h --file-type --color=auto" # [fs] Human-readable colored listing with file type indicators (Linux)
    alias ll="ls -lF --color=auto"            # [fs] Long colored listing with file type indicators (Linux)

    # don't delete / or prompt if deleting more than 3 files at a time #
    #alias rm='rm -I --preserve-root'
fi
alias tree='tree -N --noreport' # [fs] Print raw non-printable chars and omit summary report
#alias dir='dir --color=auto'        # = ls
#alias vdir='vdir --color=auto'      # = ls -l

## File Editing & Safety ##
alias vi='vim'   # [editor] Map vi to vim
alias edit='vim' # [editor] Quick editor alias
if command -v colordiff >/dev/null 2>&1; then
    alias diff='colordiff' # [editor] Colorize diff output when colordiff is installed
fi
# confirmation #
#alias mv='mv -i'
#alias cp='cp -i'
#alias ln='ln -i'

## Search (grep) ##
alias grep='grep --color=auto'    # [search] Highlight matched patterns
alias fgrep='grep -F --color=auto' # [search] Fixed-string grep with color
alias e='grep -E --color=auto'    # [search] Extended-regex grep with color

## Network & Tunneling ##
alias ping='ping -c 5'              # [network] Stop after sending 5 ECHO_REQUEST packets
alias pingfast='ping -c 100 -i 0.2' # [network] Send 100 pings at 0.2s interval
alias wget='wget --show-progress'   # [network] Show progress bar during downloads
alias cf="cloudflared"              # [network] Shorthand for Cloudflare Tunnel CLI

## Shell Utilities & Time ##
alias path='echo -e ${PATH//:/\\n}' # [shell] Print PATH entries one per line
alias now='date +"%T"'              # [shell] Print current time (HH:MM:SS)
alias nowtime=now                   # [shell] Alias for current time
alias nowdate='date +"%d-%m-%Y"'    # [shell] Print current date (DD-MM-YYYY)

## Documentation & Markdown ##
# [docs] Convert directory tree output into Markdown links
alias mdtree="tree -f --charset utf8 | sed -E  -e 's:\./::g' -e 's:─ (.*)/(.*)$:─ [\2](\1/\2):g' -e 's/^(.── )(.*)$/\1[\2](\2)/g' -e 's/$/  /g'"
# [docs] Generate README.md with current directory title and linked file tree
alias genREADME='echo $(basename $(pwd)) >README.md; mdtree >> README.md'

## Development & Python ##
alias n='pnpm' # [node] Shorthand for pnpm

# [python] Prefer Python 3 over Python 2.7 for default python and python-config aliases
if command -v python3 >/dev/null 2>&1; then
    alias python='python3'
    alias python-config='python3-config'
else
    alias python='python2.7'
    alias python-config='python2.7-config'
fi
alias py-config='python-config' # [python] Shorthand for python-config

# [python] Print Python library directory from python-config --ldflags
get_python-config-dir () {
    local cfg_cmd=""
    if command -v python3-config >/dev/null 2>&1; then
        cfg_cmd="python3-config"
    elif command -v python-config >/dev/null 2>&1; then
        cfg_cmd="python-config"
    elif command -v python2.7-config >/dev/null 2>&1; then
        cfg_cmd="python2.7-config"
    else
        echo "python-config is not installed"
        return 127
    fi

    # 取得第一個參數並移除開頭的 -L (Get the first flag and remove -L prefix)
    local python_config_dir
    python_config_dir=$("${cfg_cmd}" --ldflags | awk '{print $1}')
    python_config_dir=${python_config_dir#-L}

    echo "${python_config_dir}"
}

## Media ##
alias music_play="mplayer -shuffle -- */**.mp3" # [media] Shuffle and play local MP3 files with mplayer

## Database ##
alias mysqlliva='mysql --defaults-group-suffix=liva' # [db] Connect to liva MySQL using [clientliva] in ~/.my.cnf

## Operations & Automation ##
alias ap='ansible-playbook' # [ops] Shorthand for ansible-playbook

# [ai] Load LLM CLI provider profile aliases (claude / codex)
# 來源 (owner): ~/projects/ai/cc-plugin/scripts/aliases.sh
if [ -f "${HOME}/projects/ai/cc-plugin/scripts/aliases.sh" ]; then
    # shellcheck disable=SC1090
    . "${HOME}/projects/ai/cc-plugin/scripts/aliases.sh"
fi
