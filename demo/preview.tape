# Reproducible terminal preview for monorose README
# Regenerate with: docker compose -f demo/compose.yaml build debian && vhs demo/preview.tape

Output assets/preview.gif

Set Shell "bash"
Set FontFamily "MesloLGS Nerd Font Mono"
Set FontSize 14
Set Width 1240
Set Height 600
Set Padding 24
Set Margin 18
Set MarginFill "#171716"
Set BorderRadius 12
Set WindowBar Colorful
Set Framerate 24
Set TypingSpeed 45ms
Set CursorBlink false

Set Theme { "name": "monorose", "black": "#171716", "red": "#ff6b6b", "green": "#9be15d", "yellow": "#f5849a", "blue": "#a8a8a2", "magenta": "#f5849a", "cyan": "#d4d4ce", "white": "#f2f2ee", "brightBlack": "#5e5b55", "brightRed": "#ff6b6b", "brightGreen": "#9be15d", "brightYellow": "#f5849a", "brightBlue": "#c2c2bc", "brightMagenta": "#f9b4c2", "brightCyan": "#f2f2ee", "brightWhite": "#ffffff", "background": "#0e0e0e", "foreground": "#f2f2ee", "selection": "#222220", "cursor": "#f5849a" }

Hide
Type "docker compose -f demo/compose.yaml run --rm -u demo debian zsh -l"
Enter
Sleep 2s
Type "clear && ff"
Enter
Sleep 600ms
Show

Sleep 1.3s

Type "ll"
Enter
Sleep 1.8s

Type "source .venv/bin/activate"
Enter
Sleep 1.2s

Type "gd"
Enter
Sleep 2.2s

Type "export MONOROSE_MARK=prod"
Enter
Sleep 1.4s

Type "false"
Enter
Sleep 1.6s

Type "unset MONOROSE_MARK && deactivate"
Enter
Sleep 1s

Hide
Type "exit"
Enter
Sleep 500ms
