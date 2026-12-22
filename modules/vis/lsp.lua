local lspc = require('plugins/vis-lspc')
local menu = require('menu')
local pick = require('pick')
local M = vis.modes
local L = {}

L.EMPTY = {}

local json = lspc.json
local pure_encode, pure_decode = json.encode, json.decode
local cjson_path = os.getenv('VIS_CJSON')
local cjson_open = cjson_path and package.loadlib(cjson_path, 'luaopen_cjson')
local cjson_ok, cjson = pcall(cjson_open or error)
if cjson_ok and type(cjson) == 'table' then
	cjson = cjson.new()
	cjson.encode_sparse_array(true)
	local null, cnull = json.null, cjson.null
	local empty = setmetatable({}, cjson.array_mt)
	local function to_c(v)
		if v == null then
			return cnull
		elseif v == L.EMPTY then
			return empty
		elseif type(v) ~= 'table' then
			return v
		end
		local out = {}
		for k, x in pairs(v) do
			out[k] = to_c(x)
		end
		return out
	end
	local function from_c(v)
		for k, x in pairs(v) do
			if x == cnull then
				v[k] = null
			elseif type(x) == 'table' then
				from_c(x)
			end
		end
		return v
	end
	json.encode = function(obj)
		return cjson.encode(to_c(obj))
	end
	json.decode = function(s)
		local ok, v = pcall(cjson.decode, s)
		if not ok then
			return pure_decode(s)
		end
		if v == cnull then
			return null
		end
		return type(v) == 'table' and from_c(v) or v
	end
else
	json.encode = function(obj, as_key)
		if obj == L.EMPTY then
			return '[]'
		end
		return pure_encode(obj, as_key)
	end
end

lspc.menu_cmd = 'fzf'
lspc.message_level = 2
lspc.autoconfirm_edits = true
lspc.workspace_edit_remember_cursor = false
lspc.universal_root_globs = { '.git' }
lspc.fallback_dirname_as_root = true

local ts = { name = 'typescript', cmd = 'typescript-language-server --stdio', roots = { 'package.json', 'tsconfig.json' } }

lspc.ls_map = {
	go = {
		name = 'gopls',
		cmd = 'gopls -remote=auto',
		roots = { 'go.work', 'go.mod' },
		settings = {
			gopls = {
				gofumpt = true,
				hints = {
					assignVariableTypes = true,
					compositeLiteralFields = true,
					constantValues = true,
					functionTypeParameters = true,
					parameterNames = true,
					rangeVariableTypes = true,
				},
			},
		},
	},
	nix = { name = 'nil', cmd = 'nil', settings = { ['nil'] = { nix = { flake = { autoArchive = false } } } } },
	sql = { name = 'sqls', cmd = 'sqls' },
	javascript = ts,
	typescript = ts,
	html = { name = 'html', cmd = 'vscode-html-language-server --stdio' },
	css = { name = 'css', cmd = 'vscode-css-language-server --stdio' },
	json = { name = 'json', cmd = 'vscode-json-language-server --stdio' },
	templ = { name = 'templ', cmd = 'templ lsp', roots = { 'go.mod' } },
	svelte = { name = 'svelte', cmd = 'svelteserver --stdio', roots = { 'package.json' } },
	dockerfile = { name = 'docker', cmd = 'docker-langserver --stdio' },
	dockercompose = { name = 'compose', cmd = 'docker-compose-langserver --stdio' },
	tailwind = {
		name = 'tailwindcss',
		cmd = 'tailwindcss-language-server --stdio',
		roots = { 'package.json' },
		settings = { tailwindCSS = { validate = true, includeLanguages = { templ = 'html' } } },
	},
}

local tailwind_syntaxes = { html = true, css = true, javascript = true, typescript = true, svelte = true, templ = true }

local function uses_tailwind(path)
	local dir = path:match('^(.*)/')
	local cmd = 'd=' .. "'" .. dir:gsub("'", "'\\''") .. "'"
		.. '; while [ "$d" != / ]; do [ -f "$d/package.json" ] && grep -q tailwindcss "$d/package.json" && exit 0;'
		.. ' ls "$d"/tailwind.config.* >/dev/null 2>&1 && exit 0; d=$(dirname "$d"); done; exit 1'
	return vis:pipe('', cmd) == 0
end

local function attach_tailwind(win)
	local prev = vis.win
	vis.win = win
	vis:command('lspc-open tailwind')
	vis.win = prev
end

vis.events.subscribe(vis.events.WIN_OPEN, function(win)
	local path = win.file.path
	if not path or not tailwind_syntaxes[win.syntax] or not lspc.ls_map.tailwind or not uses_tailwind(path) then
		return
	end
	win.tailwind = true
	local ls = lspc.running.tailwindcss
	if ls and ls.initialized then
		attach_tailwind(win)
	elseif not ls then
		vis:command('lspc-start-server tailwind')
	end
end)

vis.events.subscribe(lspc.events.LS_INITIALIZED, function(ls)
	if ls.name ~= 'tailwindcss' then
		return
	end
	for win in vis:windows() do
		if win.tailwind then
			attach_tailwind(win)
		end
	end
end)

for _, key in ipairs({
	'gr', 'gi', ' D', ' e', ' n', ' N', ' o', '<F2>', '<F3>', '<C-K>', ']d', '[d', ' q',
	'gd', 'gD', '<C-]>', '<C-t>', '<C-o>',
}) do
	vis:unmap(M.NORMAL, key)
end

function L.jump_back()
	pick.back()
end

local function uri_to_path(uri)
	return (uri:gsub('^file://', ''):gsub('%%(%x%x)', function(h)
		return string.char(tonumber(h, 16))
	end))
end

local cwd
local function rel_path(path)
	if not cwd then
		local _, out = vis:pipe('', 'pwd')
		cwd = (out or ''):gsub('\n$', '')
	end
	if path and cwd ~= '' and path:sub(1, #cwd + 1) == cwd .. '/' then
		return path:sub(#cwd + 2)
	end
	return path or ''
end

local function read_lines(path, cache)
	if cache[path] then
		return cache[path]
	end
	local lines
	for w in vis:windows() do
		if w.file.path == path then
			lines = w.file.lines
			break
		end
	end
	if not lines then
		lines = {}
		local f = io.open(path, 'r')
		if f then
			for l in f:lines() do
				lines[#lines + 1] = l
			end
			f:close()
		end
	end
	cache[path] = lines
	return lines
end

local function context_doc(lines, line)
	local out = {}
	local from = math.max(1, line - 10)
	local to = math.min(#lines, line + 14)
	for i = from, to do
		out[#out + 1] = (i == line and '> ' or '  ') .. string.format('%4d  %s', i, lines[i] or '')
	end
	return table.concat(out, '\n')
end

local goto_labels = {
	definition = 'definition',
	declaration = 'declaration',
	typeDefinition = 'type definition',
	implementation = 'implementation',
	references = 'references',
}

function L.go_to(method)
	local win = vis.win
	local params = { position = L.position(win) }
	if method == 'references' then
		params.context = { includeDeclaration = false }
	end
	local ok = L.request(win, method, params, function(result)
		local list = {}
		if type(result) == 'table' then
			if result.uri or result.targetUri then
				list = { result }
			else
				for _, item in ipairs(result) do
					list[#list + 1] = item
				end
			end
		end
		local locs = {}
		for _, loc in ipairs(list) do
			local uri = loc.uri or loc.targetUri
			local range = loc.range or loc.targetSelectionRange or loc.targetRange
			if uri and range and range.start then
				locs[#locs + 1] = {
					path = uri_to_path(uri),
					line = range.start.line + 1,
					col = range.start.character + 1,
				}
			end
		end
		local label = goto_labels[method] or method
		if #locs == 0 then
			return vis:info('no ' .. label .. ' found')
		end
		if #locs == 1 then
			return pick.open(locs[1].path, locs[1].line, locs[1].col)
		end
		local cache = {}
		local items = {}
		for i, l in ipairs(locs) do
			local lines = read_lines(l.path, cache)
			local first = (lines[l.line] or ''):match('^%s*(.-)%s*$') or ''
			items[i] = {
				text = string.format('%s:%d:%d  \27[2m%s\27[0m', rel_path(l.path), l.line, l.col, first),
				doc = context_doc(lines, l.line),
				l = l,
			}
		end
		local choice = menu.select(items, { height = 16, width = 120 })
		if choice and choice.l then
			pick.open(choice.l.path, choice.l.line, choice.l.col)
		end
	end)
	if not ok then
		vis:info('no language server')
	end
end

local symbol_kinds = {
	'file', 'mod', 'ns', 'pkg', 'class', 'mth', 'prp', 'fld', 'ctor', 'enum',
	'ifc', 'fn', 'var', 'cst', 'str', 'num', 'bool', 'arr', 'obj', 'key', 'null',
	'enum', 'struct', 'event', 'op', 'tparam',
}

function L.symbols()
	local win = vis.win
	if not win.file.path then
		return vis:info('no file')
	end
	local ok = L.request(win, 'documentSymbol', {}, function(result)
		local cache = {}
		local items = {}
		local function add_syms(syms, depth)
			for _, s in ipairs(syms or {}) do
				local range = s.selectionRange or s.range or (s.location and s.location.range)
				local path = (s.location and s.location.uri and uri_to_path(s.location.uri)) or win.file.path
				if range and range.start then
					local pos = range.start
					local tag = symbol_kinds[s.kind] or tostring(s.kind or '?')
					local sline = pos.line + 1
					local lines = read_lines(path, cache)
					items[#items + 1] = {
						text = string.format('%s\27[2m[%s]\27[0m %s', string.rep('  ', depth), tag, s.name),
						doc = context_doc(lines, sline),
						path = path,
						line = sline,
						col = pos.character + 1,
					}
				end
				if s.children then
					add_syms(s.children, depth + 1)
				end
			end
		end
		add_syms(result, 0)
		if #items == 0 then
			return vis:info('no symbols')
		end
		local choice = menu.select(items, { height = 18, width = 120 })
		if choice then
			pick.open(choice.path, choice.line, choice.col)
		end
	end)
	if not ok then
		vis:info('no language server')
	end
end

vis:map(M.NORMAL, 'grr', function() L.go_to('references') end, 'references')
vis:map(M.NORMAL, 'gr', function() L.go_to('references') end, 'references')
vis:map(M.NORMAL, 'gri', function() L.go_to('implementation') end, 'implementation')
vis:map(M.NORMAL, 'gi', function() L.go_to('implementation') end, 'implementation')
vis:map(M.NORMAL, 'grd', function() L.go_to('definition') end, 'definition')
vis:map(M.NORMAL, 'gd', function() L.go_to('definition') end, 'definition')
vis:map(M.NORMAL, '<C-]>', function() L.go_to('definition') end, 'definition')
vis:map(M.NORMAL, 'grD', function() L.go_to('declaration') end, 'declaration')
vis:map(M.NORMAL, 'gD', function() L.go_to('declaration') end, 'declaration')
vis:map(M.NORMAL, 'grt', function() L.go_to('typeDefinition') end, 'type definition')
vis:map(M.NORMAL, 'grn', function()
	local win = vis.win
	local range = win.file:text_object_word(win.selection.pos)
	local word = range and win.file:content(range) or ''
	vis:feedkeys(':lspc-rename ' .. word)
end, 'rename')
vis:map(M.NORMAL, 'gO', L.symbols, 'document symbols')
vis:map(M.NORMAL, 'grb', L.jump_back, 'jump back')
vis:map(M.NORMAL, '<C-t>', L.jump_back, 'jump back')
vis:map(M.NORMAL, '<C-o>', L.jump_back, 'jump back')

function L.position(win)
	return { line = win.selection.line - 1, character = win.selection.col - 1 }
end

function L.servers(win)
	local list = {}
	local open = win.file.path and lspc.open_files[win.file.path]
	for ls in pairs(open and open.language_servers or {}) do
		if ls.initialized then
			list[#list + 1] = ls
		end
	end
	return list
end

function L.request(win, method, params, on_response)
	local ls = win.file.path and lspc.get_running_ls(win)
	if not ls or not ls.initialized then
		return nil
	end
	if not ls:is_file_opened(win.file) then
		vis:command('lspc-open')
	end
	if not ls:is_file_opened(win.file) then
		return nil
	end
	params.textDocument = { uri = lspc.path_to_uri(win.file.path) }
	ls:call_text_document_method(method, params, win, { on_response = on_response })
	return ls
end

local function run_action(ls, win, action, done)
	done = done or function() end
	if not action.edit and not action.command and action.data then
		ls:call_method('codeAction/resolve', action, win, {
			on_response = function(resolved)
				if resolved and (resolved.edit or resolved.command) then
					run_action(ls, win, resolved, done)
				else
					done()
				end
			end,
		})
		return
	end
	if action.edit then
		lspc.apply_workspace_edit(action.edit)
	end
	local command = type(action.command) == 'table' and action.command or (type(action.command) == 'string' and action)
	if command then
		ls:call_method('workspace/executeCommand', {
			command = command.command,
			arguments = command.arguments or L.EMPTY,
		}, win, { on_response = done })
	else
		done()
	end
end

function L.organize_imports(win, done)
	local file = win.file
	local last = #file.lines
	local ls
	ls = L.request(win, 'codeAction', {
		range = { start = { line = 0, character = 0 }, ['end'] = { line = last, character = 0 } },
		context = { diagnostics = L.EMPTY, only = { 'source.organizeImports' } },
	}, function(result)
		local action = result and result[1]
		if action then
			run_action(ls, win, action, done)
		else
			done()
		end
	end)
	return ls ~= nil
end

function L.code_action()
	local diag = require('diag')
	local win = vis.win
	local diagnostics = {}
	for _, d in ipairs(diag.at_line(win, win.selection.line)) do
		if d.lsp then
			local l = d.lsp
			diagnostics[#diagnostics + 1] = {
				range = l.range,
				severity = l.severity,
				code = l.code,
				source = l.source,
				message = l.message,
				data = l.data,
			}
		end
	end
	local pos = L.position(win)
	local ls
	ls = L.request(win, 'codeAction', {
		range = { start = pos, ['end'] = pos },
		context = { diagnostics = #diagnostics > 0 and diagnostics or L.EMPTY },
	}, function(result, err)
		if err or not result or #result == 0 then
			return vis:info(err and err.message or 'no code actions')
		end
		local rank = { quickfix = 1, refactor = 2, source = 3 }
		local function r(a)
			return rank[(a.kind or ''):match('^[^.]*')] or 4
		end
		for i, a in ipairs(result) do
			a.i = i
		end
		table.sort(result, function(x, y)
			return r(x) < r(y) or (r(x) == r(y) and x.i < y.i)
		end)
		local items = {}
		for i, a in ipairs(result) do
			items[i] = { text = a.title .. (a.kind and ('  \27[2m' .. a.kind .. '\27[0m') or ''), action = a }
		end
		local choice = menu.select(items, { width = 70 })
		if not choice then
			return
		end
		run_action(ls, win, choice.action)
	end)
	if not ls then
		vis:info('no language server')
	end
end

local function hover_text(c)
	if type(c) == 'string' then
		return c
	end
	if type(c) ~= 'table' then
		return ''
	end
	if type(c.value) == 'string' then
		return c.value
	end
	local parts = {}
	for _, item in ipairs(c) do
		local v = type(item) == 'table' and item.value or item
		if type(v) == 'string' and v ~= '' then
			parts[#parts + 1] = v
		end
	end
	return table.concat(parts, '\n---\n')
end

function L.hover()
	local win = vis.win
	local main = win.file.path and lspc.get_running_ls(win)
	local servers = {}
	for _, ls in ipairs(L.servers(win)) do
		table.insert(servers, ls == main and 1 or #servers + 1, ls)
	end
	if #servers == 0 then
		return vis:info('no language server')
	end
	local params = {
		textDocument = { uri = lspc.path_to_uri(win.file.path) },
		position = L.position(win),
	}
	local function try(i)
		local ls = servers[i]
		if not ls then
			return vis:info('no hover info')
		end
		ls:call_text_document_method('hover', params, win, {
			on_response = function(result)
				local text = hover_text(type(result) == 'table' and result.contents)
				if text:match('^%s*$') then
					return try(i + 1)
				end
				if vis.win == win then
					menu.view(text, { markdown = true })
				end
			end,
		})
	end
	try(1)
end

vis:unmap(M.NORMAL, 'K')
vis:map(M.NORMAL, 'K', L.hover, 'hover docs')
vis:map(M.NORMAL, 'gra', L.code_action, 'code actions')

return L
