if vim.g.loaded_dotfiles_desktop_theme then
  return
end
vim.g.loaded_dotfiles_desktop_theme = true

local schemes = {
  ['charcoal-orange'] = 'kanagawa-dragon',
  ['catppuccin-mocha'] = 'catppuccin-mocha',
  dracula = 'dracula',
  ['gruvbox-dark'] = 'gruvbox',
  nord = 'nord',
  ['tokyo-night'] = 'tokyonight-night',
}
local directory = vim.fn.expand('~/.config/desktop')
local active_scheme

local function apply()
  local ok, lines = pcall(vim.fn.readfile, directory .. '/theme.toml')
  if not ok then
    return
  end
  for _, line in ipairs(lines) do
    if line:match('^%s*%[') then
      break
    end
    local scheme = schemes[line:match('^%s*palette%s*=%s*"([%w-]+)"')]
    if scheme then
      -- Only colorschemes already exposed by installed plugins are eligible.
      local available = #vim.api.nvim_get_runtime_file('colors/' .. scheme .. '.vim', false) > 0
        or #vim.api.nvim_get_runtime_file('colors/' .. scheme .. '.lua', false) > 0
      if available and active_scheme ~= scheme then
        vim.o.background = 'dark'
        local applied, err = pcall(vim.cmd.colorscheme, scheme)
        if applied then
          active_scheme = scheme
        else
          vim.notify('Desktop colorscheme: ' .. tostring(err), vim.log.levels.WARN)
        end
      end
      return
    end
  end
end

local group = vim.api.nvim_create_augroup('DotfilesDesktopTheme', { clear = true })
-- Plugins can report a family name instead of the selected variant (Kanagawa).
vim.api.nvim_create_autocmd('ColorScheme', { group = group, callback = function() active_scheme = nil end })
vim.api.nvim_create_autocmd({ 'VimEnter', 'FocusGained' }, { group = group, callback = apply })
apply()

local watcher = vim.uv.new_fs_event()
if watcher then
  local started = watcher:start(directory, {}, function(err, filename)
    if not err and (not filename or filename == 'theme.toml') then
      vim.schedule(apply)
    end
  end)
  if started then
    vim.api.nvim_create_autocmd('VimLeavePre', {
      group = group,
      callback = function()
        watcher:stop()
        watcher:close()
      end,
    })
  else
    watcher:close()
  end
end
