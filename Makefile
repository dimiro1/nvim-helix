# Tests and local runs use an isolated XDG_CONFIG_HOME whose nvim/ entry is a
# symlink to this repo: nvim then treats the repo as its config dir, and the
# committed vim.pack lockfile (nvim-pack-lock.json) is written in-repo.
# Read before the isolated XDG_CONFIG_HOME below replaces it.
USER_CONFIG := $(or $(XDG_CONFIG_HOME),$(HOME)/.config)
XDG := $(CURDIR)/.testenv
export XDG_CONFIG_HOME := $(XDG)/config
# isolated data dir: vim.pack installs plugins here, so the committed
# lockfile reflects only this config's declared plugins — not whatever else
# lives in the user's real ~/.local/share/nvim
export XDG_DATA_HOME := $(XDG)/data
# hermetic zoxide db: tests cd around and must not pollute the real one
export _ZO_DATA_DIR := $(XDG)/zoxide
# isolated state dir: workspace sessions from tests stay out of ~/.local/state
export XDG_STATE_HOME := $(XDG)/state

.PHONY: bootstrap test fennel test-fennel test-review-live run check palettes extras install-extras clean

$(XDG)/config/nvim:
	mkdir -p $(XDG)/config $(XDG)/zoxide
	ln -sfn $(CURDIR) $(XDG)/config/nvim

# First boot installs plugins via vim.pack, then blocks until tree-sitter
# parsers are compiled (install() is async; idempotent when already done).
bootstrap: $(XDG)/config/nvim
	nvim --headless "+lua require('nvim-treesitter').install(require('config.plugins').parsers):wait(600000)" "+lua print('boot ok')" +qa

# claudecode.nvim writes an IDE lock file per booted child; keep them out of
# the real ~/.claude/ide, where a running claude CLI would offer them.
# Test-only: `make run` keeps the real dir so /ide can find that session.
test: export CLAUDE_CONFIG_DIR := $(XDG)/claude
test: bootstrap
	nvim --headless -c "lua require('mini.test').setup()" -c "lua MiniTest.run($(if $(FILE),{ collect = { find_files = function() return { '$(FILE)' } end } }))"

# Compile every module before replacing any working Lua files.
FENNEL ?= fennel
FENNEL_THEMES := anysphere modus redshift
FENNEL_MODULES := options plugins lsp keymap_actions keymap_specs keymaps async workflows \
	themes/core $(FENNEL_THEMES:%=themes/%) anysphere modus redshift \
	themes/redshift/zed themes/redshift/sublime \
	redshift_highlights modus_highlights breadcrumbs statusline/style statusline/layout statusline \
	float windows terminal termbg document_highlight processes zoxide zoom claude git github \
	go languages/go languages/typescript languages/python languages/java languages/fennel languages/lua \
	worktrunk worktrunk_command worktrees worktree_picker project explorer permalink picker_ui pickers commands \
	annotate/path annotate/prompt annotate/log annotate/cache annotate/stream annotate/documents annotate/context \
	annotate/render annotate/ranges annotate/process annotate \
	annotate_cache annotate_stream annotate_context annotate_render \
	review/check review/stack review/git review/state review/github review/worktree review/refresh review
FENNEL_FTPLUGINS := go
# These sources mirror their output paths under fnl/. Install the entry point last.
FENNEL_FILES := scripts/test_review_live tests/helpers/editor tests/helpers/expect \
	tests/test_startup tests/test_options tests/test_terminal tests/test_editing tests/test_textobjects \
	tests/test_async tests/test_git tests/test_annotate_stream tests/test_modus_palettes \
	tests/test_commands tests/test_pickers \
	tests/test_explorer tests/test_zoom tests/test_zoxide \
	tests/test_go tests/test_breadcrumbs tests/test_claude \
	tests/test_termbg tests/test_anysphere \
	tests/test_annotate_cache tests/test_permalink tests/test_processes \
	tests/test_modus tests/test_redshift tests/test_statusline \
	tests/test_plugins tests/test_keymaps tests/test_lsp \
	tests/test_annotate tests/test_annotate_context tests/test_annotate_render \
	tests/test_worktrees tests/test_review \
	init
fennel test-fennel:
	@set -e; tmp=$$(mktemp -d .fennel.XXXXXX); \
	trap 'rm -rf "$$tmp"' EXIT; \
	compile() { \
		src="$$1"; out="$$2"; \
		mkdir -p "$$tmp/$$(dirname "$$out")"; \
		echo "-- Generated from $$src by make fennel. Edit the Fennel source." > "$$tmp/$$out"; \
		$(FENNEL) --globals vim --compile "$$src" >> "$$tmp/$$out"; \
	}; \
	for name in $(FENNEL_MODULES); do \
		compile "fnl/config/$$name.fnl" "lua/config/$$name.lua"; \
	done; \
	for name in $(FENNEL_FTPLUGINS); do \
		compile "fnl/ftplugin/$$name.fnl" "after/ftplugin/$$name.lua"; \
	done; \
	for name in $(FENNEL_FILES); do \
		compile "fnl/$$name.fnl" "$$name.lua"; \
	done; \
	compile fnl/build_themes.fnl build_themes.lua; \
	nvim --clean -l "$$tmp/lua/config/options.lua"; \
	mkdir -p "$$tmp/colors"; \
	nvim --clean -l "$$tmp/build_themes.lua" "$$tmp" $(FENNEL_THEMES); \
	for out in $(FENNEL_MODULES:%=lua/config/%.lua) $(FENNEL_FTPLUGINS:%=after/ftplugin/%.lua) \
		$$(cd "$$tmp" && echo colors/*.lua) $(FENNEL_FILES:%=%.lua); do \
		if [ "$@" = fennel ]; then \
			mkdir -p "$$(dirname "$$out")"; mv "$$tmp/$$out" "$$out"; \
		else diff -u "$$out" "$$tmp/$$out"; fi; \
	done; \
	if [ "$@" = test-fennel ]; then \
		$(FENNEL) fnl/test_keymap_macros.fnl; \
		$(FENNEL) fnl/test_commands.fnl; \
		$(FENNEL) fnl/test_pack.fnl; \
		$(FENNEL) fnl/test_highlight_macros.fnl; \
		$(FENNEL) fnl/test_macro_errors.fnl; \
		for check in test_keymap_specs test_autocmds test_workflows test_picker_dependencies test_statusline test_lsp; do \
			compile "fnl/$$check.fnl" "$$check.lua"; \
			nvim --clean -l "$$tmp/$$check.lua"; \
		done; \
	fi

# Optional real GitHub compatibility check; the default suite mocks gh only.
# Supply a repo, stack number, and the known open PR order (comma-separated).
test-review-live: export CLAUDE_CONFIG_DIR := $(XDG)/claude
test-review-live: bootstrap
	nvim --headless -c "luafile scripts/test_review_live.lua"

# Interactive session against this repo without touching ~/.config
run: $(XDG)/config/nvim
	nvim

# Check with the editor's Lua settings without starting plugins or language servers.
check: $(XDG)/config/nvim
	nvim --clean --headless "+lua io.write(vim.json.encode(dofile('lua/config/languages/lua.lua').server.settings.Lua))" +q > $(XDG)/luarc-check.json
	lua-language-server --check $(CURDIR) --configpath $(XDG)/luarc-check.json --checklevel=Warning

# Regenerate the Modus/Standard palettes from fresh upstream clones. The
# script reads the Elisp as data; nothing from the clones is executed.
UPSTREAM := $(XDG)/upstream
# Terminal themes generated from local colorschemes.
extras:
	nvim --clean --headless "+set rtp^=." "+lua local r = require('config.redshift'); for path, render in pairs(r.extras) do vim.fn.mkdir(vim.fs.dirname(path), 'p'); vim.fn.writefile(render(), path) end" +qa

# Copy the committed themes to where each program looks for them.
GHOSTTY_THEMES ?= $(USER_CONFIG)/ghostty/themes
ZED_THEMES ?= $(USER_CONFIG)/zed/themes
ifeq ($(shell uname),Darwin)
SUBLIME_USER ?= $(HOME)/Library/Application Support/Sublime Text/Packages/User
else
SUBLIME_USER ?= $(USER_CONFIG)/sublime-text/Packages/User
endif
install-extras:
	install -d "$(GHOSTTY_THEMES)" "$(ZED_THEMES)" "$(SUBLIME_USER)"
	install -m 644 extras/ghostty/redshift "$(GHOSTTY_THEMES)/redshift"
	install -m 644 extras/ghostty/redshift-midnight "$(GHOSTTY_THEMES)/redshift-midnight"
	install -m 644 extras/zed/redshift.json "$(ZED_THEMES)/redshift.json"
	install -m 644 extras/zed/redshift-midnight.json "$(ZED_THEMES)/redshift-midnight.json"
	install -m 644 extras/sublime/Redshift.sublime-color-scheme "$(SUBLIME_USER)/Redshift.sublime-color-scheme"

palettes:
	rm -rf $(UPSTREAM) && mkdir -p $(UPSTREAM)
	git clone -q --depth 1 https://github.com/protesilaos/modus-themes $(UPSTREAM)/modus-themes
	git clone -q --depth 1 https://github.com/protesilaos/standard-themes $(UPSTREAM)/standard-themes
	nvim --clean -l scripts/modus_palettes.lua $(UPSTREAM)/modus-themes $(UPSTREAM)/standard-themes lua/config/modus_palettes.lua

clean:
	rm -rf $(XDG)
