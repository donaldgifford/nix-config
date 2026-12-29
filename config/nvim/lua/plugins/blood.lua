-- Blood (https://blood-lang.org): filetype, indentation, Tree-sitter and LSP,
-- following editors/nvim/README.md in the Blood repository.
-- The `blood` binary and the editor files both come from Nix, at the same
-- release (home/common/blood.nix).

-- Linked here by Home Manager. Absent until the host has switched to a
-- generation that has it; the plugin is skipped then.
local blood_nvim = vim.fn.stdpath("data") .. "/blood-nvim"

return {
	-- Filetype detection, indentation, comment settings and the Tree-sitter
	-- queries. A local directory: lazy.nvim does not clone or lock it.
	{
		dir = blood_nvim,
		name = "blood.nvim",
		lazy = false,
		cond = function()
			return vim.uv.fs_stat(blood_nvim) ~= nil
		end,
	},

	-- The parser is not in nvim-treesitter's list, so register it. Twice: once
	-- now, because LazyVim installs `ensure_installed` before nvim-treesitter
	-- fires its TSUpdate event and would skip an unknown language, and again on
	-- that event, because nvim-treesitter reloads its parser list on updates.
	-- LazyVim then starts highlighting and folds for any filetype with an
	-- installed parser; no FileType autocmd is needed here.
	{
		"nvim-treesitter/nvim-treesitter",
		opts = function(_, opts)
			local function register()
				require("nvim-treesitter.parsers").blood = {
					install_info = { url = "https://github.com/anomalyco/tree-sitter-blood" },
				}
			end
			register()
			vim.api.nvim_create_autocmd("User", { pattern = "TSUpdate", callback = register })
			vim.list_extend(opts.ensure_installed, { "blood" })
		end,
	},

	-- `blood lsp` over stdio. Read-only for now: diagnostics, hover,
	-- go-to-definition and symbols; no completion, formatting or rename.
	{
		"neovim/nvim-lspconfig",
		opts = {
			servers = {
				blood = {
					mason = false,
					cmd = { "blood", "lsp" },
					filetypes = { "blood" },
					-- workspace.blood first, so workspace members attach at the
					-- workspace root.
					root_dir = function(bufnr, on_dir)
						local name = vim.api.nvim_buf_get_name(bufnr)
						local root = vim.fs.root(name, "workspace.blood")
							or vim.fs.root(name, "package.blood")
							or vim.fs.root(name, ".git")
						if root then
							on_dir(root)
						end
					end,
				},
			},
		},
	},
}
