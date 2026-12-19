#!/usr/bin/env bash

# See https://gitlab.gnome.org/World/bazaar/blob/main/docs/overview.md#hooks

# run this to troubleshoot:
# G_MESSAGES_DEBUG=BAZAAR::HOOKS flatpak run io.github.kolunmi.Bazaar
# also add -x here

set -eou pipefail

HOOK_ID="${BAZAAR_HOOK_ID:-}"
DIALOG_RESPONSE_ID="${BAZAAR_HOOK_DIALOG_RESPONSE_ID:-}"
TRANSACTION_APPID="${BAZAAR_TS_APPID:-}"
TRANSACTION_TYPE="${BAZAAR_TS_TYPE:-}"
STAGE="${BAZAAR_HOOK_STAGE:-}"
TEMP_FILE="/tmp/bazaar-hook-choice"

pick_action() {
  printf '%s' "$1" > "$TEMP_FILE"
}

find_action() {
  if [[ -f "$TEMP_FILE" ]]; then
    cat "$TEMP_FILE"
  fi
}

host_spawn() {
  if [[ -f "/.flatpak-info" ]]; then
    flatpak-spawn --host "$@"
  else
    echo "we are not in a flatpak? Everything is probabbly gonna be broken if we are not"
    exit 1
  fi

}

brew_eval() {
  local args="$1"
  printf 'eval "$(/home/linuxbrew/.linuxbrew/bin/brew shellenv)" && %s' "$args"
}

spawn_and_detach() {
  host_spawn "$@" >/dev/null 2>&1 &
}

escape_evil() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

make_popup_terminal_shellcmd() {
  local cmd="$1"
  local qcmd
  qcmd=$(escape_evil "$cmd")
  local script="
  trap 'exit 130' INT
  printf 'About to run:\n%s\n\nIs this ok [y/N]: ' ${qcmd} 1>&2
  read -r ans || exit 130
  case \"\$ans\" in
    [yY]|[yY][eE][sS]) ;;
    *) exit 130 ;;
  esac
  ${cmd}
  rc=\$?
  printf '\nDone. Press ENTER to close.\n' 1>&2
  read -r _ || true
  exit \$rc
  "
  printf 'exec /bin/bash -c %s' "$(escape_evil "$script")"
}

spawn_popup_terminal() {
  local cmd="$1"
  local wrapped
  wrapped=$(make_popup_terminal_shellcmd "$cmd")

  # we have no xdg-terminal-exec in aurora right now?
  # wait for https://specifications.freedesktop.org/terminal-intent/latest ?
  if host_spawn command -v xdg-terminal-exec >/dev/null 2>&1; then
    spawn_and_detach xdg-terminal-exec /bin/bash -c "$wrapped"
  elif host_spawn command -v konsole >/dev/null 2>&1; then
    spawn_and_detach konsole -e /bin/bash -c "$wrapped"
  else
    echo "we have no terminal, probably shouldn't run this"
    exit 1
  fi
}

spawn_brew() {
  local brew_cmd
  brew_cmd=$(brew_eval "$*") || return
  spawn_popup_terminal "$brew_cmd"
}

spawn_brew_ublue() {
  local cask="$1"
  spawn_brew "brew trust --tap ublue-os/tap && brew tap ublue-os/tap && brew install --cask ${cask}"
}

matches_appid() {
  local group="$1"
  local appid="${2:-}"

  case "$group" in
    jetbrains)
      case "$appid" in
        com.jetbrains.*|com.google.AndroidStudio) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    vscode)
      case "$appid" in
        com.visualstudio.code*) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    vscodium)
      case "$appid" in
        com.vscodium.codium*) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    neovim)
      case "$appid" in
        io.neovim.nvim) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    helix)
      case "$appid" in
        com.helix_editor.Helix) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    micro)
      case "$appid" in
        io.github.zyedidia.micro) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    zed)
      case "$appid" in
        dev.zed.Zed) return 0 ;;
        *) return 1 ;;
      esac
      ;;
    *)
      return 1
      ;;
  esac
}

handle_cask_hook() {
  local group="$1"
  local pkg="$2"
  local source="${3:-ublue}"

  case "$STAGE" in
    setup)
      if [[ "$TRANSACTION_TYPE" = "install" ]] && matches_appid "$group" "$TRANSACTION_APPID"; then
        printf 'ok'
      else
        printf 'pass'
      fi
      ;;
    setup-dialog)
      printf 'ok'
      ;;
    teardown-dialog)
      if [[ "$DIALOG_RESPONSE_ID" = "run-brew" ]]; then
        pick_action "$DIALOG_RESPONSE_ID"
        printf 'ok'
      else
        printf 'abort'
      fi
      ;;
    catch)
      printf 'abort'
      ;;
    action)
      local action
      action=$(find_action)
      if [[ "$action" = "run-brew" ]]; then
       case "$source" in
          brew)  spawn_brew "brew install ${pkg}" || true ;;
          ublue) spawn_brew_ublue "$pkg" || true ;;
          *)     return 1 ;;
        esac
      fi
      printf ''
      ;;
    teardown)
      # always prevent installation of the flatpak in favor of brew
      printf 'deny'
      ;;
  esac
}

response="pass"
case "$HOOK_ID" in
  jetbrains-toolbox)
    response=$(handle_cask_hook "jetbrains" "jetbrains-toolbox-linux" "ublue")
    ;;
  vscode)
    response=$(handle_cask_hook "vscode" "visual-studio-code-linux" "ublue")
    ;;
  vscodium)
    response=$(handle_cask_hook "vscodium" "vscodium-linux" "ublue")
    ;;
  neovim)
    response=$(handle_cask_hook "neovim" "neovim" "brew")
    ;;
  helix)
    response=$(handle_cask_hook "helix" "helix" "brew")
    ;;
  micro)
    response=$(handle_cask_hook "micro" "micro" "brew")
    ;;
  zed)
    response=$(handle_cask_hook "zed" "zed" "brew")
    ;;
esac

printf '%s\n' "$response"
