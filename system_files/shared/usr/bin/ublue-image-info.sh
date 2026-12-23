#!/usr/bin/env bash

set -eou pipefail


check_bootc_booted() {
  local status=0
  mountpoint -q /sysroot || status=$?

  case "$status" in
    0)
      ;;
    32)
      # probably in a container or something here
      exit 0
      ;;
    *)
      ;;
  esac
}

check_backend() {
  if [[ -f /run/ostree-booted ]]; then
    BACKEND=ostree
  else
    BACKEND=composefs
    echo "are we on composefs backend, probably nothing that we can use right now to get that info without root"; exit 1
  fi
}

is_signed() {
  if [[ ${BACKEND} == "ostree" ]]; then
    DEPLOY_ROOT=/sysroot/ostree/deploy
    OSTREE_REF=$(ostree rev-parse ostree/0/0/0)

    # ostree switched from "fedora" to "default" at some point
    stateroot=fedora
    [[ -d "${DEPLOY_ROOT}/default" ]] && stateroot=default
    DEPLOY_PATH="${DEPLOY_ROOT}/${stateroot}/deploy/${OSTREE_REF}.[0-9].origin"

    if [[ $(grep '^container-image-reference=' ${DEPLOY_PATH}) =~ signed ]]; then
      SIGNED=true
    else
      SIGNED=false
    fi

  fi
}

print_thingy() {
  echo -n "$(jq -r '"\(.["image-name"]):\(.["image-tag"])"' < /usr/share/ublue-os/image-info.json)"

  if [[ ${SIGNED} == "true" ]]; then
    echo -n " 🔐"
  else
    echo -n -e " \033[5m🔓\033[0m"
  fi
}

check_bootc_booted
check_backend
is_signed
print_thingy
