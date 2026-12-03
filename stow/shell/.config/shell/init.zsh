# Shared interactive shell settings; keep machine-specific exports in ~/.zshrc.
export ZSH="${ZSH:-$HOME/.oh-my-zsh}"
if (( ! $+functions[omz] )) && [[ -r "$ZSH/oh-my-zsh.sh" ]]; then
    ZSH_THEME="robbyrussell"
    plugins=(git)
    if [[ -r "${ZSH_CUSTOM:-$ZSH/custom}/plugins/zsh-autosuggestions/zsh-autosuggestions.plugin.zsh" ]]; then
        plugins+=(zsh-autosuggestions)
    fi
    source "$ZSH/oh-my-zsh.sh"
fi

if (( ! $+functions[compdef] )); then
    autoload -Uz compinit
    compinit
fi
zstyle ':completion:*' menu select
zmodload zsh/complist

if (( ! $+functions[_zsh_autosuggest_start] )) && [[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
fi
ZSH_AUTOSUGGEST_STRATEGY=(history completion)
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE='fg=8'
if (( $+functions[_zsh_autosuggest_start] )); then
    bindkey '^[[C' autosuggest-accept
fi

export EDITOR=nvim
[[ -n "$SSH_CONNECTION" ]] && export EDITOR=vim
alias hyprcfg='nvim ~/.config/hypr/hyprland.lua'

if (( $+commands[oh-my-posh] )); then
    eval "$(oh-my-posh init zsh --config "$HOME/.config/shell/prompt.omp.json")"
fi
[[ ! -r /usr/share/nvm/init-nvm.sh ]] || source /usr/share/nvm/init-nvm.sh
if (( $+commands[fzf] )); then
    source <(fzf --zsh)
fi
source "$HOME/.config/shell/colors.sh"
