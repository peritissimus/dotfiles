# Dotfiles

My personal dotfiles for setting up a development environment on macOS and Linux. These configurations focus on creating a productive and aesthetically pleasing terminal-based workflow.

![ScreenShotSetup](https://raw.githubusercontent.com/peritissimus/dotfiles/main/assets/setup-screenshot.png)

## Features

- **Terminal** — Rex with Fish on macOS, with Ghostty as the fallback
- **Editor** — [Standalone Neovim](nvim/README.md) with a [local tsrs plugin](nvim/tsrs.nvim/README.md) for TypeScript and JavaScript
- **Multiplexer**: Tmux configuration with Tmuxinator profiles
- **Window Management** — AeroSpace for macOS, i3 for Linux
- **Productivity**: Raycast scripts and custom utilities

## Prerequisites

- Git
- macOS or Linux
- Homebrew (for macOS)

## Installation

1. Clone the repository:
   ```bash
   git clone https://github.com/peritissimus/dotfiles.git
   cd dotfiles
   ```

2. Make the setup script executable:
   ```bash
   chmod +x setup.sh
   ```

3. Run the setup script:
   ```bash
   ./setup.sh
   ```

The setup script will:
- Install required packages via Homebrew (macOS)
- Set up Fish shell as default
- Install development tools (Node.js, Python, Rust, Go)
- Install and configure terminal utilities
- Create necessary symlinks
- Install Nerd Fonts (Meslo and FiraCode)

## Key Components

### Shell (Fish)
- Configured with Fisher package manager
- Includes Tide prompt
- Z for directory jumping
- Custom functions and aliases

### System summary (macOS)

Run `sys` for a snapshot of CPU, memory, disk, battery, network, open ports and the busiest processes. The meters adapt to the pane width. At 76 columns and wider the CPU and memory tables sit side by side. The arrow marks the sort column. Run `sys -n 10` for ten rows per list or `sys -n 0` to hide both lists. `NO_COLOR=1 sys` keeps the dashboard in monochrome. Piping or redirecting `sys` produces the plain report.

The network row shows the primary interface's address and gateway, the Wi-Fi network name, and any VPN interface. macOS hides the Wi-Fi name from command-line tools until you run `sudo ipconfig setverbose 1`. Until then `sys` shows "name hidden". For a Tailscale address it shows the machine's MagicDNS name, such as `citadel.tailnet.ts.net`. The ports row lists TCP ports that your processes listen on, grouped by process. It leaves out macOS services and ports in the dynamic range (49152 and up), which apps pick at random. Highlighted ports accept connections from the network. The rest only accept connections from this Mac. The plain report writes these as `*:4000` and `localhost:5432`.

[`scripts/sys`](scripts/sys) builds [the C program](scripts/sys.c) with Apple's Command Line Tools on first use and after edits. The executable stays in `scripts/.build/`. The report uses one system `ps` snapshot and checks listening sockets owned by your user. Run `python3 tests/test_sys.py` to check the terminal and plain layouts.

### Terminal (Rex and Ghostty)

AeroSpace opens Rex with Alt+Enter when the app is installed. Otherwise it opens Ghostty.
Install [Rex](https://www.superlogical.com/rex) separately. To set up just Rex from this checkout, run `./rex/install.sh`.

- [Server keybindings](rex/init.lua) use Ctrl+A as the prefix. Press Ctrl+A then Ctrl+R for repeat mode. Escape or Enter ends it.
- [Mac shortcuts](rex/macos/shortcuts.json) bind Command + backtick to Quick Terminal.
- The Rex installer links these two files individually and preserves differing local copies. The Lua path follows `REX_CONFIG`, then `$XDG_CONFIG_HOME/rex/init.lua`, then `~/.config/rex/init.lua`.
- After editing Lua, run `rex config check && rex config reload`. See the [Rex configuration guide](https://www.superlogical.com/rex/docs/customize/config).

On a new Mac, quit Rex and run [`./rex/macos/preferences.sh`](rex/macos/preferences.sh) to restore the selected appearance, pane, sidebar and agent naming settings. This optional step uses Rex 1.0.1 preference keys. Open Rex and use **Import Theme File** to select [perterm](rex/themes/perterm). Sessions, connections and machine IDs stay local.

For agent integration, run `rex skill setup --session-naming=false` after installing your agents. Check the generated skills and hooks with `rex skill status`.

### Editor (Neovim)

I moved from LazyVim to a [Lua config](nvim/init.lua) that uses lazy.nvim to load plugins. For TypeScript and JavaScript, my [local plugin](nvim/tsrs.nvim/README.md) connects Neovim's built-in LSP client directly to `tsrs`. Install `tsrs` in your project or on `PATH`.

Start with `Space f f` to open a file, `K` for hover, `gd` to jump to a definition and `Ctrl-o` to return. Use `Space c a` for code actions and `Space g h b` for line blame.

[Setup and shortcuts](nvim/README.md) · [What changed and how I measured it](nvim/README.md#measuring-the-migration)

### Window Management
- **macOS** — Setup installs [AeroSpace](https://nikitabobko.github.io/AeroSpace/guide) and links [aerospace.toml](aerospace/aerospace.toml). Allow AeroSpace in System Settings → Privacy & Security → Accessibility when prompted. Alt+1 through Alt+8 select workspaces. In Rex, use Ctrl+A then 1–9 to select a tab.
- **Linux**: i3 window manager configuration

### Terminal Multiplexer (Tmux)
- Custom status line
- Keybindings for efficient pane/window management
- Tmuxinator profiles for project-specific layouts

### Development Tools
- Node.js environment
- Rust toolchain
- Go development setup
- Python environment
- Various CLI utilities (ripgrep, fzf, jq, etc.)

## Directory Structure
```
dotfiles
├── setup.sh                # Main setup script
├── rex/                   # Rex bindings, Mac preferences and perterm theme
├── ghostty/               # Ghostty fallback configuration
├── alacritty/             # Alacritty (alternate terminal)
├── iterm2/                # iTerm2 color schemes
├── nvim/                  # Neovim configuration
│   ├── init.lua
│   └── lua/              # Lua configuration files
├── fish/                  # Fish shell configuration
├── starship/              # Starship prompt configuration
├── eza/                   # eza (modern ls) theme
├── tmux/                  # Tmux configuration
├── tmuxinator/            # Tmuxinator project profiles
├── aerospace/             # AeroSpace (macOS) configuration
├── i3/                    # i3 (Linux) configuration
├── raycast/               # Raycast scripts and commands
├── claude/                # Claude Code configuration and agents
├── scripts/               # Custom CLI scripts and utilities
└── tools/                 # Tool-specific configs
```

## Customization

### Adding New Configurations
1. Create a new directory for your configuration
2. Add the configuration files
3. Update `setup.sh` to include the new symlinks

### Modifying Existing Configurations
- Each tool's configuration is contained in its respective directory
- Configuration files are extensively commented for easy modification
- The setup script can be re-run after making changes

## Maintenance

To update all tools and configurations:

1. Pull the latest changes:
   ```bash
   git pull origin main
   ```

2. Re-run the setup script:
   ```bash
   ./setup.sh
   ```

## Contributing

Feel free to fork this repository and customize it for your needs. If you make improvements that might be useful to others, please submit a pull request.

## Acknowledgments

These dotfiles are inspired by and include configurations from various sources:
- [LazyVim](https://github.com/LazyVim/LazyVim)
- [Fish Shell](https://fishshell.com/)
- [Alacritty](https://github.com/alacritty/alacritty)
- Various community configurations and best practices

## License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
