# Setup and configure Sunshine Game Streaming host
[group('Apps')]
setup-sunshine ACTION="":
    #!/usr/bin/bash
    set -euo pipefail
    APP_ID="dev.lizardbyte.app.Sunshine"
    SERVICE="app-${APP_ID}.service"
    OPTION={{ ACTION }}

    flatpak_installed() {
      flatpak --system info "$APP_ID" &>/dev/null
    }

    if [ "$OPTION" == "help" ]; then
      echo "Usage: ujust setup-sunshine <option>"
      echo "  <option>: Specify the quick option to skip the prompt"
      echo "  Use 'enable' to install the Sunshine Flatpak and enable its service"
      echo "  Use 'disable' to disable the Sunshine service"
      echo "  Use 'uninstall' to disable the service and uninstall the Sunshine Flatpak"
      echo "  Use 'portal' to open the Sunshine management portal"
      echo "  Use 'exit' to exit without making changes"
      exit 0
    elif [ "$OPTION" == "" ]; then
      if flatpak_installed; then
        echo "Sunshine Flatpak is installed"
      else
        echo "Sunshine Flatpak is not installed"
      fi
      if systemctl is-enabled --user --quiet "$SERVICE" 2>/dev/null; then
        echo "Service is Enabled"
      else
        echo "Service is Disabled"
      fi
      OPTION=$(gum choose "Enable" "Disable" "Uninstall" "Open Portal" "Exit")
    fi
    if [[ "${OPTION,,}" =~ ^enable ]]; then
      flatpak --system install -y flathub "$APP_ID"
      # Installs the user service, udev rules and uhid module config on the host
      flatpak run --command=additional-install.sh "$APP_ID"
      # Clear out the service from the old RPM, it has the same name
      systemctl disable --user --now "$SERVICE" 2>/dev/null || true
      systemctl enable --user --now "$SERVICE"
    elif [[ "${OPTION,,}" =~ ^disable ]]; then
      systemctl disable --user --now "$SERVICE"
    elif [[ "${OPTION,,}" =~ ^(remove|uninstall) ]]; then
      systemctl disable --user --now "$SERVICE" 2>/dev/null || true
      if flatpak_installed; then
        flatpak run --command=remove-additional-install.sh "$APP_ID" || true
        flatpak --system uninstall -y "$APP_ID"
      else
        echo "Sunshine Flatpak is not installed."
      fi
    elif [[ "${OPTION,,}" =~ ^(portal|open) ]]; then
      echo "Opening Sunshine management portal..."
      xdg-open https://localhost:47990
    elif [[ "${OPTION,,}" =~ ^exit ]]; then
      echo "Exiting without making changes."
      exit 0
    fi
