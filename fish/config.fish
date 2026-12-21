set fish_greeting

# Enable vi mode for command line editing
fish_vi_key_bindings

# Group environment variables together
set -gx EDITOR nvim
# Static path: the opt/ symlink follows brew upgrades, so no JVM is started to find it.
set -gx JAVA_HOME /opt/homebrew/opt/openjdk@17/libexec/openjdk.jdk/Contents/Home
set -gx PATH $HOME/.gem/bin $PATH

# Each secret is guarded on its own name: one shared guard means a shell that
# inherits any single key skips fetching every other one. Empty counts as
# missing, so a lookup that failed once is retried in the next shell.
function __load_secret --argument-names var service
    if set -q $var; and test -n "$$var"
        return
    end
    set -gx $var (security find-generic-password -a "$USER" -s "$service" -w 2>/dev/null)
end

function __load_secrets
    __load_secret OPENAI_API_KEY OPENAI_API_KEY
    __load_secret LINEAR_API_KEY LINEAR_API_KEY
    __load_secret GROQ_API_KEY GROQ_API_KEY
    __load_secret GEMINI_API_KEY GEMINI_API_KEY
    __load_secret CLOUDFLARE_API_TOKEN cloudflare-api-token
    __load_secret CLOUDFLARE_ACCOUNT_ID cloudflare-account-id
end

# Six keychain reads cost ~75ms. An interactive shell does them just before
# its first command runs, so the prompt does not wait for them.
if status is-interactive
    function __load_secrets_once --on-event fish_preexec
        functions -e __load_secrets_once
        __load_secrets
    end
else
    __load_secrets
end
set -gx NX_TUI false

# Development tools setup
## Homebrew (static equivalent of `brew shellenv`)
set -gx HOMEBREW_PREFIX /opt/homebrew
set -gx HOMEBREW_CELLAR /opt/homebrew/Cellar
set -gx HOMEBREW_REPOSITORY /opt/homebrew
fish_add_path --global --move --path /opt/homebrew/bin /opt/homebrew/sbin
if not contains -- /opt/homebrew/share/info $INFOPATH
    set -gx INFOPATH /opt/homebrew/share/info $INFOPATH
end
# Ensure Homebrew bash (5.x) is used before system bash (3.2)
fish_add_path --prepend /opt/homebrew/bin

## Dotfiles scripts
# Framework path for bash-oo-framework (used by scripts)
set -gx BASH_OO_FRAMEWORK "$HOME/dotfiles/scripts/lib"
# Add scripts to PATH so they're available as commands
fish_add_path "$HOME/dotfiles/scripts"

## NVM (Node Version Manager)
set -gx NVM_DIR ~/.nvm
function nvm
    bass source $NVM_DIR/nvm.sh --no-use ';' nvm $argv
end

# Only auto-select Node in interactive shells. Same result as
# `nvm use default`, without starting python3, bash and nvm.sh (~250ms).
if status is-interactive; and test -r $NVM_DIR/alias/default
    read -l __nvm_default <$NVM_DIR/alias/default
    # Follow alias chains such as lts/* -> lts/krypton -> v24.14.1.
    for __i in 1 2 3 4 5
        test -f "$NVM_DIR/alias/$__nvm_default"; or break
        read __nvm_default <"$NVM_DIR/alias/$__nvm_default"
    end
    set -l __nvm_dirs $NVM_DIR/versions/node/v(string replace -r '^v' '' -- $__nvm_default)*
    if set -q __nvm_dirs[1]
        set -gx NVM_BIN $__nvm_dirs[-1]/bin
        set -gx NVM_INC $__nvm_dirs[-1]/include/node
        contains -- $NVM_BIN $PATH; or set -gx PATH $NVM_BIN $PATH
    end
end

## Go
set -gx GOPATH $HOME/go
fish_add_path $GOPATH/bin

## Flutter and Android
set -gx ANDROID_HOME $HOME/Library/Android/sdk
fish_add_path $HOME/development/flutter/bin \
    $ANDROID_HOME/tools \
    $ANDROID_HOME/tools/bin \
    $ANDROID_HOME/platform-tools \
    $ANDROID_HOME/emulator

fish_add_path /opt/homebrew/opt/coreutils/libexec/gnubin

## Other paths
fish_add_path /usr/local/bin $HOME/.pub-cache/bin

## Terminal CLI: Rex when installed, else Ghostty
set -l rex_cli_dir "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS"
if test -x "$rex_cli_dir/rex"
    fish_add_path --global --append "$rex_cli_dir"
else if test -d /Applications/Ghostty.app/Contents/MacOS
    fish_add_path --global --append /Applications/Ghostty.app/Contents/MacOS
end
set -gx CPPFLAGS "-I/opt/homebrew/opt/openjdk@17/include"
set -x PATH $HOME/.cargo/bin $PATH

# Interactive-only inits: skip for `fish -c` (scripts, tmux popups, etc.)
if status is-interactive
    # Init scripts are cached per binary: the first line of each cache file holds
    # the resolved binary path, so a brew upgrade (new Cellar path) regenerates it.
    # Delete ~/.cache/fish-init to force a rebuild.
    set -g __fish_init_cache $HOME/.cache/fish-init
    function __cached_init --argument-names name bin
        set -l key "# "(path resolve $bin)
        set -l file $__fish_init_cache/$name.fish
        set -l first
        test -r $file; and read first <$file
        if test "$first" != "$key"
            mkdir -p $__fish_init_cache
            begin
                echo $key
                switch $name
                    case starship
                        $bin init fish --print-full-init
                    case zoxide
                        $bin init fish
                    case atuin
                        # The session id is set below without starting atuin.
                        $bin init fish | string match -v 'set -gx ATUIN_SESSION (atuin uuid)'
                    case mise
                        # Drop the PATH snapshot and the initial hook-env call:
                        # the fish_prompt hook applies the env before the first prompt.
                        $bin activate fish | string match -rv '^(set -gx PATH .*|__mise_env_eval)$'
                end
            end >$file
        end
        source $file
    end

    __cached_init zoxide /opt/homebrew/bin/zoxide
    __cached_init starship /opt/homebrew/bin/starship

    set -gx ATUIN_SESSION (printf '%04x%04x-%04x-4%03x-%04x-%04x%04x%04x' \
        (random 0 65535) (random 0 65535) (random 0 65535) (random 0 4095) \
        (random 32768 49151) (random 0 65535) (random 0 65535) (random 0 65535))
    __cached_init atuin /opt/homebrew/bin/atuin

    # mise: auto-activation is disabled globally (set -U MISE_FISH_AUTO_ACTIVATE 0,
    # its vendor conf.d runs before this file) — activate for interactive shells only.
    __cached_init mise /opt/homebrew/opt/mise/bin/mise
    functions -e __cached_init
end

# Use the terminal palette for file previews and directory listings.
set -gx BAT_THEME ansi
set -gx EZA_CONFIG_DIR "$HOME/.config/eza"

# Aliases (grouped by functionality)
## Development tools
alias startenv=". .venv/bin/activate.fish"
alias lz="lazygit"
alias ld="lazydocker"
alias tf="terraform"
alias mux="tmuxinator"
alias tt="tmux a -t"
alias ts="tmux new -s"
alias yz='yazi'

## Dotfiles scripts (available via PATH, aliases for convenience/shorter names)
alias pf="prettier"           # Run prettier on git modified files

## Git-related
alias timelygit='GIT_SSH_COMMAND="ssh -i ~/.ssh/timely_key" git'

## Project-specific
alias linear="npm run dev --"

## Modern CLI tool replacements
alias cat="bat"
alias find="fd"

alias monopgcli="PGPASSWORD=mononest pgcli -h postgres.mononest.local -p 5433 -U mononest -d mononest_dev"

## Obsidian
function obs --description "Open a file in Obsidian vault 'NoteBook'"
    if test (count $argv) -eq 0
        echo "Usage: obs <file_path>"
        return 1
    end

    set file_path $argv[1]
    open "obsidian://open?vault=NoteBook&file=$file_path"
end

## Keychain secret management
function secret-add --description "Store a secret in macOS keychain"
    if test (count $argv) -eq 0
        echo "Usage: secret-add <service-name> [password]"
        echo "Example: secret-add OPENAI_API_KEY"
        return 1
    end

    set service_name $argv[1]

    if test (count $argv) -ge 2
        set password $argv[2]
    else
        read -s -P "Enter password for $service_name: " password
    end

    security add-generic-password -a "$USER" -s "$service_name" -w "$password" -U

    if test $status -eq 0
        echo "✓ Secret '$service_name' stored in keychain"
    else
        echo "✗ Failed to store secret"
        return 1
    end
end

set -gx PATH $PATH /opt/homebrew/Cellar/tmuxinator/3.3.3/libexec

# Garmin Connect IQ SDK
set -x PATH $PATH "$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/connectiq-sdk-mac-8.2.0-2025-05-27-67ddf1dcb/bin"

# bun
set --export BUN_INSTALL "$HOME/.bun"
set --export PATH $BUN_INSTALL/bin $PATH




# Added by LM Studio CLI (lms)
set -gx PATH $PATH $HOME/.lmstudio/bin
# End of LM Studio CLI section


# Added by Antigravity
fish_add_path $HOME/.antigravity/antigravity/bin

set -gx PATH "/opt/homebrew/opt/postgresql@16/bin" $PATH

function envsource
    for line in (cat $argv | grep -v '^#' | grep -v '^$')
        set item (string split -m 1 '=' $line)
        set -gx $item[1] $item[2]
    end
end

# opencode
fish_add_path $HOME/.opencode/bin

# Added by OrbStack: command-line tools and integration
# This won't be added again if you remove it.
source ~/.orbstack/shell/init2.fish 2>/dev/null || :

# Resolve the listing and preview commands after the final PATH change.
fish_add_path --global --move --path "$HOME/.local/bin"
set -l listing eza
command -sq lez; and set listing lez
alias ls="$listing"
alias ll="$listing -l --group-directories-first --sort=name"
alias la="$listing -la"
alias tree="$listing --tree"

# Validate the entire JSON document, even when reading a single field.
if status is-interactive; and command -sq sjq
    alias sjq="sjq --no-od"
end

# Dog accepts RGB themes only. The low byte in dog-ansi.json encodes an ANSI
# foreground (e.g. #000020 = 32 = green). Drop the painted background and padding.
if status is-interactive; and test -x "$HOME/.local/bin/dog"; and command -sq perl; and command -sq less
    set -l dog_theme (path dirname (path resolve (status filename)))/dog-ansi.json
    function dog --inherit-variable dog_theme --description "Preview a file in terminal colors"
        if test "$TERM" = dumb
            set -fx NO_COLOR 1
        end
        if not isatty stdout; or test -n "$NO_COLOR"; or test (count $argv) -ne 1; or string match -q -- '-*' "$argv[1]"
            command dog $argv
            return
        end
        command dog --theme "$dog_theme" --color=always --terminal-width "$COLUMNS" -- "$argv[1]" |
            perl -pe 's/\e\[48;2;0;0;0m(?: +(?=\e\[0m))?//g; s/\e\[38;2;0;0;/\e[/g' |
            less -FRX
        return $pipestatus[1]
    end
end
