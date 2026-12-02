# Tests and local runs use an isolated XDG_CONFIG_HOME whose nvim/ entry is a
# symlink to this repo: nvim then treats the repo as its config dir, and the
# committed vim.pack lockfile (nvim-pack-lock.json) is written in-repo.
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

.PHONY: bootstrap test test-review-live run check palettes extras clean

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
	nvim --headless -c "lua require('mini.test').setup()" -c "lua MiniTest.run()"

# Optional real GitHub compatibility check; the default suite mocks gh only.
# Supply a repo, stack number, and the known open PR order (comma-separated).
test-review-live: export CLAUDE_CONFIG_DIR := $(XDG)/claude
test-review-live: bootstrap
	nvim --headless -c "luafile scripts/test_review_live.lua"

# Interactive session against this repo without touching ~/.config
run: $(XDG)/config/nvim
	nvim

# lua_ls type-check over the whole repo, with the same settings the editor
# uses (lua/config/lsp.lua) — keep the two in sync when editing either.
check: $(XDG)/config/nvim
	nvim --clean --headless "+lua io.write(vim.json.encode({ runtime = { version = 'LuaJIT' }, workspace = { checkThirdParty = false, library = { vim.env.VIMRUNTIME, '\$${3rd}/luv/library' } }, diagnostics = { globals = { 'MiniTest' } } }))" +q > $(XDG)/luarc-check.json 2>/dev/null
	lua-language-server --check $(CURDIR) --configpath $(XDG)/luarc-check.json --checklevel=Warning

# Regenerate the Modus/Standard palettes from fresh upstream clones. The
# script reads the Elisp as data; nothing from the clones is executed.
UPSTREAM := $(XDG)/upstream
# Terminal themes generated from local colorschemes.
extras:
	mkdir -p extras/ghostty
	nvim --clean --headless "+set rtp^=." "+lua vim.fn.writefile(require('config.redshift').ghostty(require('config.redshift').palette), 'extras/ghostty/redshift')" +qa

palettes:
	rm -rf $(UPSTREAM) && mkdir -p $(UPSTREAM)
	git clone -q --depth 1 https://github.com/protesilaos/modus-themes $(UPSTREAM)/modus-themes
	git clone -q --depth 1 https://github.com/protesilaos/standard-themes $(UPSTREAM)/standard-themes
	nvim --clean -l scripts/modus_palettes.lua $(UPSTREAM)/modus-themes $(UPSTREAM)/standard-themes lua/config/modus_palettes.lua

clean:
	rm -rf $(XDG)
