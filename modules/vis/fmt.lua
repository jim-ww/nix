local lspc = require('plugins/vis-lspc')
local lsp = require('lsp')

local M = {}

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

local function biome(extra)
	return function(path)
		return 'biome format ' .. (extra or '') .. ' --stdin-file-path=' .. sh(path)
	end
end

local function sorted(path)
	return biome()(path)
		.. ' | biome check --write --unsafe --only=nursery/useTailwindSortedClasses --config-path="$VIS_BIOME_SORT" --stdin-file-path='
		.. sh(path)
end

local function has_ls()
	local ls = vis.win and lspc.get_running_ls(vis.win)
	return ls and ls.initialized
end

local function go(path)
	if has_ls() then
		return 'gofumpt'
	end
	return 't=$(mktemp --suffix=.go -p '
		.. sh(path:match('^(.*)/') or '.')
		.. ' .vis-fmt-XXXXXX) || exit 1; trap \'rm -f "$t"\' EXIT; cat > "$t" && gopls -remote=auto imports -w "$t" && gofumpt < "$t"'
end

local function const(cmd)
	return function()
		return cmd
	end
end

M.by_ext = {
	go = go,
	templ = const('templ fmt'),
	nix = const('nixfmt -'),
	lua = const('stylua -'),
	py = const('ruff format -'),
	js = sorted,
	jsx = sorted,
	ts = sorted,
	tsx = sorted,
	html = biome('--config-path="$VIS_BIOME_HTML"'),
	css = biome(),
	json = biome(),
}

local function trim(text)
	return (text:gsub('[ \t]+\n', '\n'):gsub('\n+$', '\n'))
end

function M.format(file, path)
	local text = file:content(0, file.size)
	local out = text
	local formatter = path and M.by_ext[path:match('%.([^./]+)$')]
	if formatter then
		local status, stdout, stderr = vis:pipe(text, formatter(path))
		if status ~= 0 then
			vis:info('format failed: ' .. ((stderr or ''):match('[^\n]+') or status))
			return
		end
		out = stdout or text
	end
	local win = vis.win
	if win and win.syntax ~= 'diff' then
		out = trim(out)
	end
	if out == text then
		return
	end
	local line, col
	if win and win.file == file then
		line, col = win.selection.line, win.selection.col
	end
	file:delete(0, file.size)
	file:insert(0, out)
	if line then
		win.selection:to(line, col)
	end
end

vis.events.subscribe(vis.events.FILE_SAVE_PRE, function(file, path)
	M.format(file, path)
	return true
end)

local organizing = {}

vis.events.subscribe(vis.events.FILE_SAVE_POST, function(file, path)
	local win = vis.win
	if not path or not path:match('%.go$') or organizing[path] or not win or win.file ~= file or not has_ls() then
		return
	end
	organizing[path] = true
	local started = lsp.organize_imports(win, function()
		if win.file == file and file.modified then
			vis:command('w')
		end
		organizing[path] = nil
	end)
	if not started then
		organizing[path] = nil
	end
end)

vis:map(vis.modes.NORMAL, ' f', function()
	M.format(vis.win.file, vis.win.file.path)
end, 'format file')

return M
