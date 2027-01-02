#!/usr/bin/env bash

# Warn on every login while Secure Boot is on but Universal Blue's key isn't enrolled.

set -uo pipefail

SETUP_CONFIG_FILE="${SETUP_CONFIG_FILE:-/etc/ublue-os/setup.json}"
KEY="/etc/pki/akmods/certs/akmods-ublue.der"
# Holds the enrollment request until the next reboot, where shim clears it whether or not it was accepted
PENDING_REQUEST="/sys/firmware/efi/efivars/MokNew-605dab50-e046-4300-abb6-3dd810dd8b23"
DOCS_URL="https://docs.getaurora.dev/guides/install-guide/#secure-boot-information"

[[ "$(jq -r '."check-secureboot"' "$SETUP_CONFIG_FILE" 2>/dev/null)" == "false" ]] && exit 0
[[ -f "$KEY" ]] || exit 0

SB_STATE="$(LC_ALL=C mokutil --sb-state 2>&1)"
[[ "$SB_STATE" == *"SecureBoot enabled"* && "$SB_STATE" != *"validation is disabled"* ]] || exit 0

needs_enrollment() {
  [[ ! -e "$PENDING_REQUEST" ]] &&
    [[ "$(LC_ALL=C mokutil --test-key "$KEY" 2>/dev/null)" == *"is not enrolled"* ]]
}

# Show the notification again after either button, until it's dismissed or enrollment is requested
while needs_enrollment; do
  ACTION=$(notify-send \
    --app-name=Aurora \
    --icon=security-low \
    --urgency=critical \
    --action="enroll=Enroll Key" \
    --action="info=More Info" \
    "Secure Boot key is not enrolled" \
    "Secure Boot is on, but Aurora's key isn't enrolled. Drivers like NVIDIA's won't load until it is."
  )

  case "$ACTION" in
    enroll)
      # Keep the instructions on screen until the user is done reading them
      konsole --separate -e bash -c 'ujust enroll-secure-boot-key; echo; read -rp "Press Enter to exit"'
      ;;
    info) xdg-open "$DOCS_URL" ;;
    *) exit 0 ;;
  esac
done
