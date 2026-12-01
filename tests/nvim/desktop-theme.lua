local root = assert(vim.env.DOTFILES_TEST_ROOT)
local directory = vim.fn.expand('~/.config/desktop')
local runtime = vim.fn.expand('~/.local/share/nvim/site')
vim.fn.mkdir(directory, 'p')
vim.fn.mkdir(runtime .. '/colors', 'p')
vim.opt.runtimepath:prepend(runtime)

local schemes = {
  ['tokyo-night'] = 'tokyonight-night',
  ['catppuccin-mocha'] = 'catppuccin-mocha',
  ['charcoal-orange'] = 'kanagawa-dragon',
  ['gruvbox-dark'] = 'gruvbox',
  nord = 'nord',
}
for _, scheme in pairs(schemes) do
  local suffix = scheme == 'gruvbox' and '.vim' or '.lua'
  local name = scheme == 'kanagawa-dragon' and 'kanagawa' or scheme
  local code = suffix == '.vim' and ('let g:colors_name = "' .. name .. '"\nlet g:theme_test_loads = get(g:, "theme_test_loads", 0) + 1')
    or ('vim.g.colors_name = ' .. string.format('%q', name)
      .. '; vim.g.theme_test_loads = (vim.g.theme_test_loads or 0) + 1')
  vim.fn.writefile({ code }, runtime .. '/colors/' .. scheme .. suffix)
end

local function select(name)
  vim.fn.writefile({ 'palette = "' .. name .. '"', '', '[colors]' }, directory .. '/theme.next')
  assert(vim.uv.fs_rename(directory .. '/theme.next', directory .. '/theme.toml'))
end
local function expect(scheme)
  assert(vim.wait(2000, function()
    return vim.g.colors_name == scheme
  end, 10), 'Expected ' .. scheme .. ', got ' .. tostring(vim.g.colors_name))
end

select('tokyo-night')
local plugin = root .. '/stow/nvim/.local/share/nvim/site/plugin/desktop-theme.lua'
dofile(plugin)
expect('tokyonight-night')
for name, scheme in pairs(schemes) do
  select(name)
  expect(scheme == 'kanagawa-dragon' and 'kanagawa' or scheme)
  local loads = vim.g.theme_test_loads
  vim.api.nvim_exec_autocmds('FocusGained', {})
  assert(vim.g.theme_test_loads == loads, 'Focus must not reload the same variant')
end

-- Missing or unknown schemes preserve the active scheme and background.
select('dracula')
vim.wait(100)
local previous = vim.g.colors_name
vim.o.background = 'light'
vim.api.nvim_exec_autocmds('FocusGained', {})
assert(vim.g.colors_name == previous and vim.o.background == 'light')
select('missing-theme')
vim.wait(100)
assert(vim.g.colors_name == previous and vim.o.background == 'light')

-- A manual colorscheme change is refreshed on focus; re-sourcing is harmless.
select('nord')
expect('nord')
vim.cmd.colorscheme('gruvbox')
vim.api.nvim_exec_autocmds('FocusGained', {})
expect('nord')
dofile(plugin)
assert(#vim.api.nvim_get_autocmds({ group = 'DotfilesDesktopTheme', event = 'FocusGained' }) == 1)

vim.fn.delete(directory .. '/theme.toml')
vim.api.nvim_exec_autocmds('FocusGained', {})
expect('nord')
print('Desktop theme: startup, atomic changes, installed-only selection and focus refresh passed')
vim.cmd.quitall()
