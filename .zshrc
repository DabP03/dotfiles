# zplug is only available on Arch/CachyOS; NixOS provides plugins natively.
if [[ -f /usr/share/zsh/scripts/zplug/init.zsh ]]; then
    source /usr/share/zsh/scripts/zplug/init.zsh

    zplug "plugins/git",   from:oh-my-zsh
    zplug "plugins/github",   from:oh-my-zsh
    zplug "plugins/fzf",   from:oh-my-zsh
    zplug "plugins/dirhistory",   from:oh-my-zsh
    zplug "plugins/fancy-ctrl-z",   from:oh-my-zsh
    zplug "zsh-users/zsh-autosuggestions", defer:2
    zplug "hlissner/zsh-autopair", defer:2
    zplug "zdharma-continuum/fast-syntax-highlighting", defer:2
    zplug "jeffreytse/zsh-vi-mode"
fi

zstyle ':completion:*' menu select

zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}

zstyle ':completion:*' verbose yes
zstyle ':completion:*:descriptions' format "$fg[yellow]%B--- %d%b"
zstyle ':completion:*:messages' format '%d'
zstyle ':completion:*:warnings' format "$fg[red]No matches for:$reset_color %d"
zstyle ':completion:*:corrections' format '%B%d (errors: %e)%b'
zstyle ':completion:*' group-name ''

ZVM_SYSTEM_CLIPBOARD_ENABLED=true
ZVM_CURSOR_STYLE_ENABLED=false

# History settings
HISTFILE=~/.zsh_history          # Location of the history file
HISTSIZE=10000                   # Number of entries kept in memory
SAVEHIST=10000                   # Number of entries saved to file
setopt appendhistory             # Append to the history file, don't overwrite it
setopt incappendhistory          # Add commands to history file immediately
setopt sharehistory              # Share history between sessions
setopt histignoredups            # Don't record duplicate entries
setopt histignorespace           # Ignore commands that start with a space

# zsh vim mode
# ZVM_CURSOR_STYLE_ENABLED=false
# ZVM_KEYTIMEOUT=0.01
# ZVM_ESCAPE_KEYTIMEOUT=0.01

ZSH_AUTOSUGGEST_STRATEGY=(completion)

source ~/.zsh/catppuccin_frappe-zsh-syntax-highlighting.zsh

alias v="nvim"
alias sv="sudo nvim"
alias ls="eza --hyperlink --color=always --icons=always"
alias pf="fzf --border=none --preview 'bat -n --color=always {}' --bind shift-up:preview-page-up,shift-down:preview-page-down"
alias vv="dev-tmux"
alias gitui="gitui -t frappe.ron"
alias fman="compgen -c | fzf | xargs man"
alias ftldr="compgen -c | fzf | xargs tldr"
alias get_idf='. $HOME/esp/esp-idf/export.sh'
alias anifetch='python ~/.config/anifetch/anifetch.py -f "$HOME/Videos/Touhou-BadApple.mp4" -s "$HOME/Videos/Touhou-BadApple.mp4" -r 10 -W 80 -H 40 -c "--symbols block+border+space-wide-inverted" -ff'

export FZF_DEFAULT_OPTS=" \
--color=bg+:#414559,bg:#303446,spinner:#f2d5cf,hl:#e78284 \
--color=fg:#c6d0f5,header:#e78284,info:#ca9ee6,pointer:#f2d5cf \
--color=marker:#f2d5cf,fg+:#c6d0f5,prompt:#ca9ee6,hl+:#e78284"

export BAT_THEME="Catppuccin Frappe"

eval "$(starship init zsh)"

# export PATH=$PATH:~/.cargo/bin/
path+=("$HOME/.bin")
path+=("$HOME/.cargo/bin:$PATH")
path+=("/usr/include/SDL2")
export PATH
export PICO_SDK_PATH="$HOME/Code/embedded/pico-sdk"

#lua
# export LUA_PATH="$HOME/.luarocks/share/lua/5.4/?.lua;$HOME/.luarocks/share/lua/5.4/?/init.lua;$LUA_PATH"
# export LUA_CPATH="$HOME/.luarocks/lib/lua/5.4/?.so;$LUA_CPATH"

export EDITOR=nvim
export VISUAL=nvim

#xdg-mime default nvim.desktop text/plain
eval "$(zoxide init zsh --cmd cd)"

# yazi
function y() {
	local tmp="$(mktemp -t "yazi-cwd.XXXXXX")" cwd
	yazi "$@" --cwd-file="$tmp"
	if cwd="$(command cat -- "$tmp")" && [ -n "$cwd" ] && [ "$cwd" != "$PWD" ]; then
		builtin cd -- "$cwd"
	fi
	rm -f -- "$tmp"
}

# git funcs
function git_all() {
    if [[ $# -ne 1 ]]
    then
        echo "Usage git_all <commit msg>"
        return
    fi
    git add .
    git commit -m "$1"
    git push
}
if (( $+functions[zplug] )); then
    zplug load
fi

# Force a steady block cursor
# 2 = steady block, 4 = steady underline, 6 = steady bar
echo -ne '\e[2 q'

# Ensure the cursor stays steady after every command execution
precmd_functions+=(set_steady_cursor)
function set_steady_cursor() {
    echo -ne '\e[2 q'
}

# Ensure the cursor stays steady when the Zsh line editor initializes
zle-line-init() {
    echo -ne '\e[2 q'
}
zle -N zle-line-init

# . "$HOME/.local/bin/env"

# Unity CLI
# case ":${PATH}:" in *:"$HOME/.local/bin":*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac

# browse
export PATH='/home/piotr/.local/bin':"$PATH"
