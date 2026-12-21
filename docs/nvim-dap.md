# Debugging in Neovim

Open the project root, put the cursor on an executable line and press `Space d b` to set a breakpoint. Press `Space d c` to launch. For Node, choose **Launch file** to start the current file or **Attach** to pick a running process.

The debugger opens the variables, watches, stack, breakpoints and console panes on startup. `Space d u` hides or restores them. Ending the session closes the panes.

## Setup

Install the adapter for your language with `:Mason`. The [DAP config](../nvim/lua/plugins/dap.lua) registers these adapters on demand.

| Language | Mason package | Configuration |
| --- | --- | --- |
| JavaScript and TypeScript | `js-debug-adapter` | Launch the file or attach with `pwa-node`. Use a project launch configuration for code that needs a build or a custom runtime. |
| Python | `debugpy` | Uses the active virtual environment, then `python3` on `PATH`. |
| Go | `delve` | Debug a file, a test or a package test. |
| C, C++ and Rust | `codelldb` | Compile with debug symbols and select the executable. |
| Bash | `bash-debug-adapter` | Supply a `bashdb` launch configuration. |

For project-specific arguments, source maps or environment variables, use `.vscode/launch.json` in the working directory. The debugger reads that file automatically. Use `:pwd` to check the working directory.

## Shortcuts

Press `Space d` followed by the key below. Uppercase letters use Shift.

| Keys | Action |
| --- | --- |
| `c` / `a` / `l` | Run or continue / run with arguments / repeat last launch |
| `b` / `B` | Toggle breakpoint / set a breakpoint condition |
| `i` / `O` / `o` | Step in / over / out |
| `C` / `g` | Run to cursor / go to line if supported |
| `j` / `k` | Move down / up the call stack |
| `w` / `e` | Inspect at cursor / evaluate expression or selection |
| `u` / `r` | Toggle debugger panes / REPL |
| `P` / `s` / `t` | Pause / inspect session / terminate |

If a launch fails, check `:messages`, `:Mason` and the adapter name in `launch.json`. For an unbound breakpoint, check that the program runs the file you opened and that any source maps point to it.
