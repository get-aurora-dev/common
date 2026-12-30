# vim: set ft=make :
########################
### aurora-system.just
########################
## Standardized verbs
# configure- = configure something that is pre-installed on the image
# install-   = install something, no uninstall or configuration provided
# setup-     = install something and also provide configuration and/or uninstallation options
# toggle-    = turn something on/off, logic can be automatic or manual selection
# fix-       = apply fix/patch/workaround for something
# foo        = no verb is used for shortcuts or something deemed important enough to use a super memorable name

# Configure Aurora-CLI Terminal Experience with Brew
[group('System')]
[no-exit-message]
aurora-cli:
    @ublue-bling
    brew bundle --file=/usr/share/ublue-os/homebrew/cli.Brewfile

# alias for install-fonts
aurora-fonts:
    @ujust install-fonts

# Install fonts from brew
[group('System')]
install-fonts:
    #!/usr/bin/bash
    echo "Installing extra fonts..."
    brew bundle --file /usr/share/ublue-os/homebrew/fonts.Brewfile

# alias for toggle-devmode
devmode:
    @ujust toggle-devmode

# Toggle between Aurora and the Developer Experience
[group('System')]
toggle-devmode:
    #!/usr/bin/env bash
    set -e
    IMAGE_INFO_FILE="${IMAGE_INFO_FILE:-/usr/share/ublue-os/image-info.json}"
    IMAGE_NAME="$(jq -rc '."image-name"' "${IMAGE_INFO_FILE}")"
    IMAGE_REF="$(jq -rc '."image-ref"' "${IMAGE_INFO_FILE}" | sed "s/.*ghcr/ghcr/")"
    CURRENT_IMAGE="${IMAGE_REF}:$(jq -rc '."image-tag"' "${IMAGE_INFO_FILE}")"
    IMAGE_BASE_NAME="$(cut -f1 -d\- <<< "${IMAGE_NAME}")"
    set +e

    if grep -q -- "-dx" <<< "${IMAGE_NAME}"; then
        gum confirm "Would you like to disable developer mode?" || exit 0
        echo "Rebasing to a non developer image"
        NEW_IMAGE="$(sed "s/\-dx//" <<< $CURRENT_IMAGE)"
        pkexec bootc switch --enforce-container-sigpolicy "${NEW_IMAGE}"
        exit 0
    fi

    gum confirm "Would you like to enable developer mode?" || exit 0
    echo "Rebasing to a developer image"
    NEW_IMAGE="$(sed "s/${IMAGE_BASE_NAME}/${IMAGE_BASE_NAME}-dx/" <<< "${CURRENT_IMAGE}")"
    pkexec bootc switch --enforce-container-sigpolicy "${NEW_IMAGE}"
    if gum confirm "Do you want to also install the default development flatpaks?" ; then
        ADD_DEVMODE=1 ujust install-system-flatpaks 0 1
    fi
    if gum confirm "Do you want to install extra monospace fonts?" ; then
        brew bundle install --file=/usr/share/ublue-os/homebrew/fonts.Brewfile
    fi
    echo "Use ujust dx-group to add your user to the correct groups and complete the installation after rebooting into the development image"

# Configure docker,incus-admin,libvirt, container manager, serial permissions
[group('System')]
dx-group:
    #!/usr/bin/env bash
    set -euo pipefail

    if [ "$EUID" -eq 0 ]; then
      echo "This script should not be run as root."
      exit 1
    fi

    append_group() {
        local group_name="$1"
        if ! grep -q "^$group_name:" /etc/group; then
            echo "Appending $group_name to /etc/group"
            grep "^$group_name:" /usr/lib/group | pkexec tee -a /etc/group > /dev/null
        fi
    }

    GROUPS_ADD=("docker" "incus-admin" "libvirt" "dialout")

    echo "Note that this has security implications and may allow writing to critical system files without authentication."
    echo "See: https://docs.docker.com/engine/install/linux-postinstall/#manage-docker-as-a-non-root-user"

    # Spacebar does not toggle items in gum v2: https://github.com/charmbracelet/gum/issues/1143
    SELECTED_GROUPS=$(gum choose --no-limit --header="Select groups (with TAB key) to add your \"${USER}\" user account to:" "${GROUPS_ADD[@]}")

    if [[ -n "$SELECTED_GROUPS" ]]; then
      mapfile -t TARGET_GROUPS <<< "$SELECTED_GROUPS"

      for GROUP in "${TARGET_GROUPS[@]}"; do
          append_group "$GROUP"
      done

      ALL_SELECTED_GROUPS=$(IFS=,; echo "${TARGET_GROUPS[*]}")

      echo "Adding \"${USER}\" to selected groups: ${ALL_SELECTED_GROUPS}"

      pkexec usermod -aG "$ALL_SELECTED_GROUPS" "$USER"

      echo "Reboot system and log back in for changes to take effect."
    else
      echo "No groups selected."
    fi

# Install system flatpaks for rebasers
[group('System')]
install-system-flatpaks $confirm="1" $dx_only="0":
    #!/usr/bin/env bash
    if [[ "$(jq '."image-flavor"' /usr/share/ublue-os/image-info.json)" =~ dx ]] ; then
        ADD_DEVMODE="${ADD_DEVMODE:-1}"
    fi
    if [ "${ADD_DEVMODE:-0}" == "1" ] ; then
        if [ "$confirm" != 0 ] ; then
            gum confirm "Install development flatpaks?" || exit 0
        fi
        brew bundle --file="${TARGET_FLATPAK_FILE:-/usr/share/ublue-os/homebrew/system-dx-flatpaks.Brewfile}"
    fi
    [ "$dx_only" == 1 ] && exit 0
    if [ "$confirm" != 0 ] ; then
        gum confirm "Install system flatpaks?" || exit 0
    fi
    brew bundle --file="${TARGET_FLATPAK_FILE:-/usr/share/ublue-os/homebrew/system-flatpaks.Brewfile}"

alias switch-stream := rebase-helper
alias switch-streams := rebase-helper
alias rollback-helper := rebase-helper

# Rebase assistant
[group('System')]
rebase-helper:
    @/usr/bin/ublue-rollback-helper

# Automatically download Bluefin's monthly dinosaur wallpapers
[group('System')]
toggle-dinosaurs hemisphere="north":
    #!/bin/bash
    if [[ "{{ hemisphere }}" != "north" && "{{ hemisphere }}" != "south" ]]; then
        echo "Error: Invalid hemisphere '{{ hemisphere }}'. Must be 'north' or 'south'."
        exit 1
    fi

    DINOSAUR_STATUS="$(systemctl --user is-enabled bluefin-wallpaper@{{ hemisphere }}.service 2>/dev/null || echo 'disabled')"

    echo "Bluefin dinosaur wallpapers ({{ hemisphere }}ern hemisphere) are currently: $DINOSAUR_STATUS"

    if [ "$DINOSAUR_STATUS" == "enabled" ]; then
        echo "Disable Bluefin dinosaur wallpapers?"
        OPTION=$(gum choose "Disable" "Cancel")
        if [ "$OPTION" = "Disable" ]; then
            systemctl --user disable --now bluefin-wallpaper@{{ hemisphere }}.service

            # set the default wallpaper again when disabling
            qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
                var allDesktops = desktops();
                for (var i = 0; i < allDesktops.length; i++) {
                    var d = allDesktops[i];
                    d.wallpaperPlugin = \"org.kde.image\";
                    d.currentConfigGroup = Array(\"Wallpaper\", \"org.kde.image\", \"General\");
                    d.writeConfig(\"Image\", \"file:///usr/share/backgrounds/default.jxl\");
                }
              "
            echo "Bluefin dinosaur wallpapers ({{ hemisphere }}ern hemisphere) disabled."
            echo "Disabling Dinosaurs. Deploying Coneheads again."
            echo "Wallpaper files remain in ~/.local/share/wallpapers/Bluefin/"
        fi
    else
        echo "Enable Bluefin dinosaur wallpapers for the {{ hemisphere }}ern hemisphere?"
        OPTION=$(gum choose "Enable" "Cancel")
        if [ "$OPTION" = "Enable" ]; then
            mkdir -p ~/.local/share/wallpapers/Bluefin
            systemctl --user enable --now bluefin-wallpaper@{{ hemisphere }}.service

            sleep 1
            if systemctl --user is-active --quiet bluefin-wallpaper@{{ hemisphere }}.service; then
                echo "Bluefin dinosaur wallpapers ({{ hemisphere }}ern hemisphere) enabled!"
                echo "Wallpapers will be downloaded to ~/.local/share/wallpapers/Bluefin/"
                echo "The wallpaper will update automatically each month."
                filename="$HOME/.local/share/wallpapers/Bluefin/{{ hemisphere }}.avif"

                qdbus-qt6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript "
                    var allDesktops = desktops();
                    for (var i = 0; i < allDesktops.length; i++) {
                        var d = allDesktops[i];
                        d.wallpaperPlugin = \"com.github.zzag.dynamic\";
                        d.currentConfigGroup = Array(\"Wallpaper\", \"com.github.zzag.dynamic\", \"General\");
                        d.writeConfig(\"Image\", \"file:///${filename}\");
                    }
                "
            else
                echo "Failed to start bluefin-wallpaper service."
                echo "Check the service status with:"
                echo "  systemctl --user status bluefin-wallpaper@{{ hemisphere }}.service"
            fi
        fi
    fi

# Configure Boot to Windows desktop entry
[group('System')]
configure-boot-to-windows:
    mkdir -p $HOME/.local/share/applications
    cp -r /usr/share/applications/dev.getaurora.boot-to-windows.desktop $HOME/.local/share/applications
    sed -i 's/Hidden=true/Hidden=false/' $HOME/.local/share/applications/dev.getaurora.boot-to-windows.desktop

# Disable IWD (Deprecated)
[group('System')]
toggle-iwd:
    #!/usr/bin/bash
    echo -e "This script disables IWD, in case it was enabled in the past. IWD was a replacement for wpa_supplicant for Wi-Fi networking."
    echo -e "The upstream IWD project is not developed anymore."
    echo -e "This script will be removed in the future."

    get_current_status() {
      if NetworkManager --print-config | grep -q '^wifi.backend=iwd'; then
        echo "Enabled"
      else
        echo "Disabled"
      fi
    }
    remove_saved_networks() {
      nmcli -t -f UUID,TYPE connection show | awk -F: '$2 ~ /802-11-wireless/ {print $1}' | while read -r uuid; do
        sudo nmcli connection delete "$uuid"
      done
    }
    disable_iwd() {
      sudo rm -f "/etc/NetworkManager/conf.d/iwd.conf"
      for f in /etc/NetworkManager/conf.d/*.conf; do
        if [[ -f "$f" ]] && grep -qE '^\s*wifi\.backend\s*=\s*iwd' "$f"; then
          sudo rm -f "$f"
        fi
      done
      remove_saved_networks
      sudo systemctl disable --now aurora-iwd-deprecation-notifier.timer 2>/dev/null || true
      echo -e "IWD disabled. Reboot required to apply changes."
    }
    # Display current status
    current_status=$(get_current_status)
    echo -e "\nCurrent IWD status: $current_status\n"

    if [[ "$current_status" == "Disabled" ]]; then
      echo "IWD is already disabled. Nothing to do."
      exit 0
    fi

    echo -e "WARNING: Changing this will remove saved Wi-Fi networks."
    echo -e "You will have to manually reconnect to Wi-Fi networks in the 'Wi-Fi & Networking' settings after reboot."

    # Prompt user for action
    CHOICE=$(gum choose "Disable IWD" "Exit without changes")
    case "$CHOICE" in
      "Disable IWD")
        disable_iwd
        ;;
      "Exit without changes")
        echo "No changes made."
        ;;
      *)
        echo "Invalid choice. Exiting without changes."
        ;;
    esac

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
