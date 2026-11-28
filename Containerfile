FROM quay.io/fedora/fedora:latest AS builder

RUN --mount=type=cache,dst=/var/cache/libdnf5 \
  dnf config-manager setopt keepcache=1 && dnf -y --setopt install_weak_deps=false install jq ImageMagick rsvg-convert just

COPY --from=ghcr.io/ublue-os/aurora-wallpapers:latest@sha256:270b3b10cd6fd54e322407275e24b86655c2472738186b1a825786ce26d4ce50 / /wallpapers

COPY /logos /logos

RUN <<EOF
set -xeuo pipefail

cd /wallpapers
rm -rf kde/*/gnome-background-properties/
mkdir -p /out/wallpapers/usr/share/wallpapers /out/wallpapers/usr/share/backgrounds
mv kde/ /out/wallpapers/usr/share/backgrounds/aurora/
cd /out/wallpapers/usr/share/backgrounds

for dir in aurora/*; do
  ln -sr "/out/wallpapers/usr/share/backgrounds/${dir}" /out/wallpapers/usr/share/wallpapers/
done

ln -sr /out/wallpapers/usr/share/backgrounds/aurora/aurora-wallpaper-6/ /out/wallpapers/usr/share/backgrounds/aurora/aurora-wallpaper-1
ln -sr /out/wallpapers/usr/share/backgrounds/aurora/aurora-wallpaper-1/ /out/wallpapers/usr/share/wallpapers/
rm -rf /wallpapers
EOF

# Here we set our default wallpaper
RUN <<EOF
set -xeuo pipefail

REV=6
ln -sr /out/wallpapers/usr/share/backgrounds/aurora/aurora-wallpaper-"${REV}"/contents/images/3840x2160.jxl /out/wallpapers/usr/share/backgrounds/default.jxl
ln -sr /out/wallpapers/usr/share/backgrounds/aurora/aurora-wallpaper-"${REV}"/contents/images/3840x2160.jxl /out/wallpapers/usr/share/backgrounds/default-dark.jxl
ln -sr /out/wallpapers/usr/share/backgrounds/aurora/aurora-wallpaper-"${REV}" /out/wallpapers/usr/share/wallpapers/Aurora
ln -sr /out/wallpapers/usr/share/backgrounds/aurora/aurora.xml /out/wallpapers/usr/share/backgrounds/default.xml
EOF

RUN <<EOF
set -xeuo pipefail

mkdir -p /out/logos/usr/share/icons/hicolor/scalable/apps
mkdir -p /out/logos/usr/share/icons/hicolor/scalable/places
mkdir -p /out/logos/usr/share/pixmaps
cp /logos/distributor-logo.svg /out/logos/usr/share/icons/hicolor/scalable
cp \
  /logos/auroralogo-white.svg \
  /logos/distributor-logo-symbolic.svg \
  /logos/auroralogo-circle-symbolic.svg \
  /logos/auroralogo-pride.svg \
  /logos/auroralogo-pride-trans.svg \
  /out/logos/usr/share/icons/hicolor/scalable/places/

cp /logos/aurora-banner.svg /out/logos/usr/share/pixmaps/
ln -sr /out/logos/usr/share/pixmaps/aurora-banner.svg /out/logos/usr/share/pixmaps/fedora-logo.svg

REPRO_FLAGS=("-define" "png:exclude-chunk=date,time")

magick -background none /logos/aurora-banner.svg -quality 90 -resize $((400-10*2))x100 -gravity center -extent 400x100 "${REPRO_FLAGS[@]}" /out/logos/usr/share/pixmaps/fedora-logo.png
magick -background none /logos/aurora-banner.svg -quality 90 -resize $((128-3*2))x32 -gravity center -extent 128x32 "${REPRO_FLAGS[@]}" /out/logos/usr/share/pixmaps/fedora-logo-small.png
magick -background none /logos/aurora-banner.svg -quality 90 -resize $((200-5*2))x50 -gravity center -extent 200x100 "${REPRO_FLAGS[@]}" /out/logos/usr/share/pixmaps/fedora_logo_med.png
magick -background none /logos/distributor-logo.svg -quality 90 -resize 256x256! "${REPRO_FLAGS[@]}" /out/logos/usr/share/pixmaps/system-logo.png
magick -background none /logos/distributor-logo.svg -quality 90 -resize 128x128! "${REPRO_FLAGS[@]}" /out/logos/usr/share/pixmaps/fedora-logo-sprite.png
magick -background none /logos/distributor-logo.svg -quality 90 -resize 256x256! "${REPRO_FLAGS[@]}" /out/logos/usr/share/pixmaps/system-logo-white.png

ln -sr /out/logos/usr/share/pixmaps/aurora-banner.svg /out/logos/usr/share/pixmaps/fedora_whitelogo.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/distributor-logo.svg /out/logos/usr/share/pixmaps/fedora-logo-sprite.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/distributor-logo.svg /out/logos/usr/share/icons/hicolor/scalable/places/distributor-logo.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/distributor-logo.svg /out/logos/usr/share/icons/hicolor/scalable/places/auroralogo-gradient.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/places/distributor-logo-symbolic.svg /out/logos/usr/share/icons/hicolor/scalable/places/auroralogo-symbolic.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/places/distributor-logo-symbolic.svg /out/logos/usr/share/icons/hicolor/scalable/places/distributor-logo-white.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/places/distributor-logo-symbolic.svg /out/logos/usr/share/icons/hicolor/scalable/places/start-here.svg
ln -sr /out/logos/usr/share/icons/hicolor/scalable/places/distributor-logo-symbolic.svg /out/logos/usr/share/icons/hicolor/scalable/apps/start-here.svg

mkdir -p /out/logos/usr/share/plymouth/themes/spinner/
magick -background none /out/logos/usr/share/pixmaps/aurora-banner.svg -quality 90 -resize $((128-3*2))x32 -gravity center -extent 128x32 "${REPRO_FLAGS[@]}" /out/logos/usr/share/plymouth/themes/spinner/watermark.png
cp /out/logos/usr/share/plymouth/themes/spinner/watermark.png /out/logos/usr/share/plymouth/themes/spinner/kinoite-watermark.png
mkdir -p /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash/images/
gzip -n -c /out/logos/usr/share/icons/hicolor/scalable/distributor-logo.svg > /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash/images/aurora_logo.svgz
curl -Lo /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash/images/busywidget.svgz https://invent.kde.org/plasma/plasma-workspace/-/raw/d3b5a422e586ee578efadfe462d0d0b5546aaa3b/lookandfeel/org.kde.breeze/contents/splash/images/busywidget.svgz
curl -Lo /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash/images/kde.svgz https://invent.kde.org/plasma/plasma-workspace/-/raw/d3b5a422e586ee578efadfe462d0d0b5546aaa3b/lookandfeel/org.kde.breeze/contents/splash/images/kde.svgz
curl -Lo /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash/images/plasma.svgz https://invent.kde.org/plasma/plasma-workspace/-/raw/d3b5a422e586ee578efadfe462d0d0b5546aaa3b/lookandfeel/org.kde.breeze/contents/splash/images/plasma.svgz
mkdir -p /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.auroralight.desktop/contents/splash/images
cp -r /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash /out/logos/usr/share/plasma/look-and-feel/dev.getaurora.auroralight.desktop/contents/
EOF
COPY /system_files/shared /out/system_files/shared

# Artwork for the Bazaar curated page, cropped from the wallpapers so the art has a single source.
# It lives in /etc/bazaar because the Bazaar flatpak can only see the host's /etc (see curated.yaml).
RUN <<EOF
set -xeuo pipefail

WALLPAPERS=/out/wallpapers/usr/share/backgrounds/aurora
OUT=/out/system_files/shared/etc/bazaar

# name, wallpaper number, crop geometry (on the 3840x2160 source)
banner() {
  magick "${WALLPAPERS}/aurora-wallpaper-${2}/contents/images/3840x2160.jxl" \
    -crop "${3}" +repage -resize 2560x -strip -quality 85 "${OUT}/${1}.jxl"
}

banner hero 5 3840x1280+0+300
banner sunset 4 3840x768+0+520
banner campfire 3 3840x768+0+1180
banner fireworks 10 3840x768+0+120
banner wizard 11 3840x768+0+350
banner builders 9 3840x768+0+1000
banner sky 6 3840x768+0+1000
EOF

# Copy default dark variant things to light variant so that it is shared
# Effectively are symlinks but we can't do that here because themes can't execute files of other themes
RUN <<EOF
set -xeuo pipefail

cp -r /out/system_files/shared/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/plasmoidsetupscripts/ /out/system_files/shared/usr/share/plasma/look-and-feel/dev.getaurora.auroralight.desktop/contents
cp -r /out/system_files/shared/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/splash/ /out/system_files/shared/usr/share/plasma/look-and-feel/dev.getaurora.auroralight.desktop/contents
cp -r /out/system_files/shared/usr/share/plasma/look-and-feel/dev.getaurora.aurora.desktop/contents/layouts /out/system_files/shared/usr/share/plasma/look-and-feel/dev.getaurora.auroralight.desktop/contents
EOF

RUN <<EOF
set -xeuo pipefail

install -d /out/system_files/shared/usr/share/bash-completion/completions
JUST_COMPLETE=bash just | sed -E 's/just/ujust/g' > /out/system_files/shared/usr/share/bash-completion/completions/ujust
EOF

RUN <<EOF
curl -fsSLo /out/system_files/shared/usr/lib/udev/rules.d/70-u2f.rules https://raw.githubusercontent.com/Yubico/libfido2/refs/heads/main/udev/70-u2f.rules
EOF


FROM scratch AS ctx
COPY system_files/nvidia /system_files/nvidia
COPY --from=builder /out/wallpapers /wallpapers
COPY --from=builder /out/logos /logos
COPY --from=builder /out/system_files/shared /system_files/shared
COPY /branding/system_files /system_files/shared
COPY /system_files /system_files
