set allow-duplicate-recipes
set ignore-comments

# Refuse to run recipes as root, except in containers (useful for testing).
_no_root := ```
    if [ "$(id -u)" -eq 0 ] && ! systemd-detect-virt --container -q; then
        echo "ujust: refusing to run as root. Run it as your normal user; recipes that need privileges use sudo/pkexec themselves." >&2
        exit 1
    fi
```

_default:
    #!/usr/bin/bash
    echo "https://docs.getaurora.dev/guides/basic-usage/#using-ujust-in-aurora"
    ujust --list --list-heading $'Available commands:\n' --list-prefix $' - '

# Imports
import "/usr/share/ublue-os/just/changelog.just"
import "/usr/share/ublue-os/just/system.just"
import "/usr/share/ublue-os/just/apps.just"
import "/usr/share/ublue-os/just/default.just"
import "/usr/share/ublue-os/just/shared.just"
import "/usr/share/ublue-os/just/update.just"
import "/usr/share/ublue-os/just/anticheat.just"
import? "/usr/share/ublue-os/just/60-custom.just"
