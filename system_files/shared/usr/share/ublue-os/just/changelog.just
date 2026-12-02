alias changelog := changelogs

# Show the changelog

changelogs:
    #!/usr/bin/bash
    CONTENT=$(curl -s https://api.github.com/repos/ublue-os/aurora/releases/latest | jq -r '.body')
      echo "$CONTENT" | glow -

changelogs-fedora:
    #!/usr/bin/bash
    if command -v rpm-ostree >/dev/null 2>&1; then
        rpm-ostree db diff --changelogs
    else
        echo "WARNING: rpm-ostree db diff is unavailable and bootc has no package-level changelog equivalent. Use 'ujust changelogs' for release notes." >&2
    fi
