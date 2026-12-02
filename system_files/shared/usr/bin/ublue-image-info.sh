#!/usr/bin/bash

# shellcheck disable=2046
echo -n "$(jq -r '"\(.["image-name"]):\(.["image-tag"])"' < /usr/share/ublue-os/image-info.json)"

case "$(ublue-bootc-compat signature)" in
	signed) echo -n " 🔐" ;;
	unsigned) echo -n -e " \033[5m🔓\033[0m" ;;
	*) : ;;
esac
