# greetd sources this before it starts the session, so the compositor and what it launches
# (rofi's apps) find ~/.local/bin. environment.d only reaches systemd user services.
case ":$PATH:" in
    *":$HOME/.local/bin:"*) ;;
    *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
