PREFIX ?= $(HOME)/.local
OLD_PLUGIN := $(HOME)/.config/omarchy/plugins/io.github.vianney-g.omatro

.PHONY: test docs bot build run install uninstall flatpak

test:
	cargo test --workspace

# Regenerates the references in docs/ from the engine code, and adds the
# current version's files to engine/saves/ (those of earlier ones stay).
docs:
	UPDATE_DOCS=1 cargo test -q -p omatro-engine -- docs_are_up_to_date files_of_earlier_versions_still_load

# Plays many games through the protocol: crashes, stuck games, broken
# invariants, and wins per deck, joker and boss. ARGS="2000 1 --endless --chaos".
bot:
	cargo run --release -q -p omatro-engine --example bot -- $(ARGS)

build:
	cargo build --release -p omatro

run: build
	./target/release/omatro

# Installs into ~/.local: binary, launcher entry and icon.
install: build
	install -Dm755 target/release/omatro $(PREFIX)/bin/omatro
	install -Dm644 pkgbuild/omatro.desktop $(PREFIX)/share/applications/omatro.desktop
	install -Dm644 pkgbuild/omatro.svg $(PREFIX)/share/icons/hicolor/scalable/apps/omatro.svg

uninstall:
	rm -f $(PREFIX)/bin/omatro $(PREFIX)/share/applications/omatro.desktop \
	  $(PREFIX)/share/icons/hicolor/scalable/apps/omatro.svg

# Builds the Flatpak and installs it for the user (see flatpak/README.md).
flatpak:
	flatpak-builder --user --install --force-clean flatpak/build flatpak/io.github.vianney_g.omatro.yml
