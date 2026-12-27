# VBScript that runs a command via hidden cmd.exe (Windows Stata \$S_SHELL)

Stata for Windows opens a visible console on every `shell`/`!`. Setting
global `S_SHELL` to `wscript //nologo //B <this.vbs>` routes those calls
through a wait + window-style-0 cmd, so focus is not stolen. The script
accepts an optional leading `/c` (cmd-style).

## Usage

``` r
stata_windows_hidden_shell_vbs_lines()
```
