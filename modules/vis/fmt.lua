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

local function sort_classes(format)
	return function(path)
		return format(path)
			.. ' | biome check --write --unsafe --only=nursery/useTailwindSortedClasses --config-path="$VIS_BIOME_SORT" --stdin-file-path='
			.. sh(path)
	end
end

local sorted = sort_classes(biome())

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
	js = sorted,
	jsx = sorted,
	ts = sorted,
	tsx = sorted,
	html = biome('--config-path="$VIS_BIOME_HTML"'),
	svelte = sort_classes(biome('--config-path="$VIS_BIOME_SVELTE"')),
	css = biome(),
	json = biome(),
}

local function trim(text)
	return (text:gsub('[ \t]+\n', '\n'):gsub('\n+$', '\n'))
end

local function line_offsets(text)
	local offsets = { 0 }
	local pos = 1
	while true do
		local nl = text:find('\n', pos, true)
		if not nl then
			break
		end
		if nl < #text then
			offsets[#offsets + 1] = nl
		end
		pos = nl + 1
	end
	offsets[#offsets + 1] = #text
	return offsets, #offsets - 1
end

local function apply_minimal(file, text, out)
	local a_off, a_n = line_offsets(text)
	local b_off, b_n = line_offsets(out)
	local prefix = 0
	while prefix < a_n and prefix < b_n do
		local a_s, a_e = a_off[prefix + 1], a_off[prefix + 2]
		local b_s, b_e = b_off[prefix + 1], b_off[prefix + 2]
		if text:sub(a_s + 1, a_e) ~= out:sub(b_s + 1, b_e) then
			break
		end
		prefix = prefix + 1
	end
	local suffix = 0
	while suffix < (a_n - prefix) and suffix < (b_n - prefix) do
		local a_s, a_e = a_off[a_n - suffix], a_off[a_n - suffix + 1]
		local b_s, b_e = b_off[b_n - suffix], b_off[b_n - suffix + 1]
		if text:sub(a_s + 1, a_e) ~= out:sub(b_s + 1, b_e) then
			break
		end
		suffix = suffix + 1
	end
	local start_byte = a_off[prefix + 1]
	local end_byte = a_off[a_n - suffix + 1]
	local b_start = b_off[prefix + 1]
	local b_end = b_off[b_n - suffix + 1]
	local repl = out:sub(b_start + 1, b_end)
	file:delete(start_byte, end_byte - start_byte)
	if repl ~= '' then
		file:insert(start_byte, repl)
	end
	return start_byte, end_byte, #repl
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
	apply_minimal(file, text, out)
	if line then
		local l = math.min(line, math.max(#file.lines, 1))
		local max_col = math.max(#(file.lines[l] or ''), 1)
		win.selection:to(l, math.min(col, max_col))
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
		local ok, same = pcall(function()
			return win.file == file and file.modified
		end)
		if ok and same and vis.win == win then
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
