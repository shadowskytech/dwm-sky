# dwm - dynamic window manager
# See LICENSE file for copyright and license details.

.SILENT:

include config.mk

USER_HOME ?= $(shell getent passwd $(or $(SUDO_USER),$(USER)) 2>/dev/null | cut -d: -f6)
OWNER     := $(or $(SUDO_USER),$(USER))
DATA_DIR  := ${USER_HOME}/.local/share/dwm-sky
CFG_DIR   := ${USER_HOME}/.config
BIN_DIR   := ${USER_HOME}/.local/bin
FONT_DIR  := ${USER_HOME}/.local/share/fonts

SRC = drw.c dwm.c util.c tomlparser.c
OBJ = ${SRC:.c=.o}

all: dwm

.c.o:
	${CC} -c ${CFLAGS} $<

${OBJ}: config.h config.mk

config.h:
	cp config.def.h $@

dwm: ${OBJ}
	${CC} -o $@ ${OBJ} ${LDFLAGS}

clean:
	rm -f dwm ${OBJ} *.orig *.rej test_tomlparser

test: debug/test_tomlparser.c tomlparser.c tomlparser.h debug/test_theme_apply.sh
	${CC} -std=c99 -pedantic -Wall -Wextra -Werror debug/test_tomlparser.c tomlparser.c -o test_tomlparser
	./test_tomlparser
	rm -f test_tomlparser
	bash debug/test_theme_apply.sh

install: all
	@echo ""
	@echo "==> Installing dwm binary and man page..."
	install -Dm755 dwm ${DESTDIR}${PREFIX}/bin/dwm
	sed "s/VERSION/${VERSION}/g" dwm.1 | install -Dm644 /dev/stdin ${DESTDIR}${MANPREFIX}/man1/dwm.1
	@echo "==> Setting up X session entries..."
	if [ ! -d ${DESTDIR}/usr/share/xsessions ]; then \
		mkdir -p ${DESTDIR}/usr/share/xsessions; \
	fi
	install -Dm644 dwm.desktop ${DESTDIR}/usr/share/xsessions/
	@echo "==> Removing legacy root-level script copies from ${DESTDIR}${PREFIX}/bin..."
	for f in scripts/*; do \
		case "$$(basename $$f)" in autostart*) continue;; esac; \
		rm -f "${DESTDIR}${PREFIX}/bin/$$(basename $$f)"; \
	done
	if [ -z "${DESTDIR}" ]; then \
		${MAKE} install-user; \
	fi
	@echo ""
	@echo "  dwm installed successfully."
	@echo "  Log out and select 'dwm', or start with: startx"
	@echo ""

install-user:
	@echo "==> Syncing local repo to data dir (preserving existing user files)..."
	mkdir -p ${DATA_DIR} ${BIN_DIR} ${FONT_DIR}
	test -f ${USER_HOME}/.xinitrc || install -Dm644 scripts/.xinitrc ${USER_HOME}/.xinitrc
	if [ "$$(realpath .)" != "$$(realpath ${DATA_DIR})" ]; then \
		if command -v rsync >/dev/null 2>&1; then \
			rsync -a --exclude='.git' --exclude='release' --exclude='*.o' --exclude='dwm' ./ ${DATA_DIR}/; \
		else \
			tar --exclude='.git' --exclude='release' --exclude='*.o' --exclude='dwm' -cf - . | tar -xf - -C ${DATA_DIR}; \
		fi; \
	fi
	@echo "==> Seeding config directories (preserving existing files)..."
	for dir in config/*/; do \
		b=$$(basename "$$dir"); \
		mkdir -p "${CFG_DIR}/$$b"; \
		(CDPATH='' cd "$$dir" && find . -type f -o -type l | while IFS= read -r f; do \
			f="$${f#./}"; \
			dst="${CFG_DIR}/$$b/$$f"; \
			test -e "$$dst" || { mkdir -p "$$(dirname "$$dst")" && cp -aL "$$f" "$$dst"; }; \
		done); \
	done
	@echo "==> Installing custom fonts to ${FONT_DIR}..."
	if [ -d config/polybar/fonts ]; then \
		cp -rf config/polybar/fonts/* ${FONT_DIR}/; \
		command -v fc-cache >/dev/null 2>&1 && fc-cache -f ${FONT_DIR} >/dev/null 2>&1 || true; \
	fi
	@echo "==> Symlinking scripts into ${BIN_DIR}..."
	for f in scripts/*; do \
		case "$$(basename $$f)" in autostart*) continue;; esac; \
		chmod +x "$$f"; \
		ln -sfn "$$(realpath "$$f")" "${BIN_DIR}/$$(basename $$f)"; \
	done
	@echo "==> Seeding user config (skipping existing files)..."
	mkdir -p ${CFG_DIR}/dwm-sky
	test -f ${CFG_DIR}/dwm-sky/hotkeys.toml || install -Dm644 config/hotkeys.toml ${CFG_DIR}/dwm-sky/hotkeys.toml
	test -f ${CFG_DIR}/dwm-sky/themes.toml  || install -Dm644 config/themes.toml  ${CFG_DIR}/dwm-sky/themes.toml
	test -f ${CFG_DIR}/dwm-sky/window-rules.toml || install -Dm644 config/window-rules.toml ${CFG_DIR}/dwm-sky/window-rules.toml
	@echo "==> Fixing permissions..."
	find ${DATA_DIR} \( -name '*.sh' -o -name '*.py' \) -print0 | xargs -0 -r chmod +x
	for dir in config/*/; do \
		b=$$(basename "$$dir"); \
		find "${CFG_DIR}/$$b" \( -name '*.sh' -o -name '*.py' \) -print0 2>/dev/null | xargs -0 -r chmod +x; \
		test -z "${SUDO_USER}" || chown -R ${OWNER}: "${CFG_DIR}/$$b"; \
	done
	if [ -n "${SUDO_USER}" ]; then \
		chown -R ${OWNER}: ${DATA_DIR} ${BIN_DIR} ${FONT_DIR} ${USER_HOME}/.xinitrc 2>/dev/null || true; \
	fi

uninstall:
	rm -f ${DESTDIR}${PREFIX}/bin/dwm \
		${DESTDIR}${MANPREFIX}/man1/dwm.1 \
		${DESTDIR}/usr/share/xsessions/dwm.desktop
	for f in scripts/*; do \
		case "$$(basename $$f)" in autostart*) continue;; esac; \
		rm -f "${DESTDIR}${PREFIX}/bin/$$(basename $$f)"; \
		if [ -z "${DESTDIR}" ]; then \
			rm -f "${BIN_DIR}/$$(basename $$f)"; \
		fi; \
	done

release: dwm
	mkdir -p release
	cp -f dwm dwm.desktop release/
	cp -rf config scripts release/
	tar -czf release/dwm-sky-${VERSION}.tar.gz -C release dwm dwm.desktop config scripts

.PHONY: all clean test install install-user uninstall release
