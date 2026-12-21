local lspc = require('plugins/vis-lspc')
local menu = require('menu')
local M = vis.modes
local L = {}

L.EMPTY = {}
local encode = lspc.json.encode
lspc.json.encode = function(obj, as_key)
	if obj == L.EMPTY then
		return '[]'
	end
	return encode(obj, as_key)
end

lspc.menu_cmd = 'fzf'
lspc.message_level = 2
lspc.autoconfirm_edits = true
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
		settings = { tailwindCSS = { validate = true } },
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

for _, key in ipairs({ 'gr', 'gi', ' D', ' e', ' n', ' N', ' o', '<F2>', '<F3>', '<C-K>', ']d', '[d', ' q' }) do
	vis:unmap(M.NORMAL, key)
end

local function cmd(c)
	return function()
		vis:command(c)
	end
end

vis:map(M.NORMAL, 'grr', cmd('lspc-references'), 'references')
vis:map(M.NORMAL, 'gri', cmd('lspc-implementation'), 'implementation')
vis:map(M.NORMAL, 'grd', cmd('lspc-definition'), 'definition')
vis:map(M.NORMAL, 'grD', cmd('lspc-declaration'), 'declaration')
vis:map(M.NORMAL, 'grt', cmd('lspc-typeDefinition'), 'type definition')
vis:map(M.NORMAL, 'grn', ':lspc-rename ', 'rename')
vis:map(M.NORMAL, 'gO', cmd('lspc-navigate-symbols'), 'document symbols')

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
	local ok = L.request(win, 'hover', { position = L.position(win) }, function(result)
		local text = hover_text(result and result.contents)
		if text == '' then
			return vis:info('no hover info')
		end
		menu.view(text)
	end)
	if not ok then
		vis:info('no language server')
	end
end

vis:unmap(M.NORMAL, 'K')
vis:map(M.NORMAL, 'K', L.hover, 'hover docs')
vis:map(M.NORMAL, 'gra', L.code_action, 'code actions')

return L
