# Flatpak

omatro's Flatpak, for distributions other than Arch (on Arch, the AUR package
follows Omarchy's theme without a sandbox). It runs on the KDE runtime, which
brings Qt 6 with Qt Multimedia and FFmpeg.

- `io.github.vianney_g.omatro.yml`: the manifest.
- `io.github.vianney_g.omatro.metainfo.xml`: the AppStream data (app stores).
- `cargo-sources.json`: the crates of `Cargo.lock`, as the build runs offline.

## Building

Needs `flatpak` and `flatpak-builder`, with Flathub and the SDK:

```sh
flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user flathub org.kde.Sdk//6.11 org.kde.Platform//6.11 \
  org.freedesktop.Sdk.Extension.rust-stable//25.08
make flatpak                              # builds and installs it for the user
flatpak run io.github.vianney_g.omatro
```

The build reuses `.flatpak-builder/`; `flatpak/build/` holds the last build.

## Releases

The release workflow (`.github/workflows/release.yml`) builds the Flatpak on
Ubuntu and attaches it to the release as a single-file bundle,
`omatro-x86_64.flatpak`; the README tells how to install it. The bundle is not
on Flathub: Flathub refuses manifests and submissions written with AI. To make
one locally, after `make flatpak`:

```sh
flatpak build-bundle --runtime-repo=https://dl.flathub.org/repo/flathub.flatpakrepo \
  ~/.local/share/flatpak/repo omatro-x86_64.flatpak io.github.vianney_g.omatro master
```

## When Cargo.lock changes

The build is offline: after any change to `Cargo.lock`, generate the crate list
again with [flatpak-cargo-generator](https://github.com/flatpak/flatpak-builder-tools/tree/master/cargo):

```sh
uv run --script flatpak-cargo-generator.py Cargo.lock -o flatpak/cargo-sources.json
```

## In the sandbox

- The game and the profile are kept in `~/.var/app/io.github.vianney_g.omatro/`,
  apart from those of the native game.
- The Omarchy theme is read when there is one (`~/.config/omarchy` and
  `~/.local/state/omarchy`, read only); Hyprland's rounding is not (no `hyprctl`
  in the sandbox), so corners keep their default.
