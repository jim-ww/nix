local lspc = require('plugins/vis-lspc')
local menu = require('menu')
local lsp = require('lsp')

local M = {}

local icons = {
	'󰉿', '󰆧', '󰊕', '', '󰜢', '󰀫', '󰠱', '', '', '󰜢', '󰑭', '󰎠', '', '󰌋', '',
	'󰏘', '󰈙', '󰈇', '󰉋', '', '󰏿', '󰙅', '', '󰆕', '󰊄',
}

local function doc_text(doc)
	if type(doc) == 'table' then
		return doc.value or ''
	end
	return doc or ''
end

local function strip_snippet(text)
	return (text:gsub('%${%d+:([^}]*)}', '%1'):gsub('%$%d+', ''):gsub('%${%d+}', ''))
end

local function prefix_start(win)
	local pos = win.selection.pos
	local line = win.file.lines[win.selection.line]
	local before = line:sub(1, win.selection.col - 1)
	local word = before:match('[%w_]*$')
	return pos - #word, word
end

local function apply(win, item, start)
	local file = win.file
	local finish = win.selection.pos
	local text = item.insertText or item.label
	local edit = item.textEdit
	if edit then
		local range = lspc.lsp_range_to_vis_range(file, edit.range or edit.insert)
		start = range.start
		finish = math.max(finish, range.finish)
		text = edit.newText
	end
	if item.insertTextFormat == 2 then
		text = strip_snippet(text)
	end
	file:delete(start, finish - start)
	file:insert(start, text)
	win.selection.pos = start + #text
	if item.additionalTextEdits and #item.additionalTextEdits > 0 then
		lspc.apply_text_edits(win, file, item.additionalTextEdits)
	end
end

local function show(win, result, manual)
	local list = result or {}
	if #list == 0 then
		return vis:info('no completions')
	end
	table.sort(list, function(a, b)
		return (a.sortText or a.label) < (b.sortText or b.label)
	end)
	local start, word = prefix_start(win)
	for _, c in ipairs(list) do
		local edit = c.textEdit
		if edit then
			local r = lspc.lsp_range_to_vis_range(win.file, edit.range or edit.insert)
			if r.start < start and win.selection.pos - r.start < 200 then
				start = r.start
				word = win.file:content(start, win.selection.pos - start)
			end
			break
		end
	end
	local items = {}
	for i, c in ipairs(list) do
		local detail = c.detail or (c.labelDetails and c.labelDetails.description) or ''
		items[i] = {
			text = (icons[c.kind] or ' ') .. ' ' .. c.label .. '  \27[2m' .. detail:gsub('\n.*', '') .. '\27[0m',
			doc = (detail ~= '' and detail .. '\n\n' or '') .. doc_text(c.documentation),
			item = c,
		}
	end
	local choice = menu.select(items, { query = word, select1 = manual, offset = #word + 4 })
	if choice then
		apply(win, choice.item, start)
	end
end

function M.complete(manual)
	local win = vis.win
	local servers = lsp.servers(win)
	if #servers == 0 then
		return vis:info('no language server')
	end
	local merged, pending = {}, #servers
	local params = {
		textDocument = { uri = lspc.path_to_uri(win.file.path) },
		position = lsp.position(win),
	}
	for _, ls in ipairs(servers) do
		ls:call_text_document_method('completion', params, win, {
			on_response = function(result)
				for _, item in ipairs(result and (result.items or result) or {}) do
					merged[#merged + 1] = item
				end
				pending = pending - 1
				if pending == 0 and vis.win == win and vis.mode == vis.modes.INSERT then
					show(win, merged, manual)
				end
			end,
		})
	end
end

function M.signature()
	local win = vis.win
	lsp.request(win, 'signatureHelp', { position = lsp.position(win) }, function(result)
		local sigs = result and result.signatures
		if sigs and #sigs > 0 then
			local sig = sigs[(result.activeSignature or 0) + 1] or sigs[1]
			vis:info(sig.label)
		end
	end)
end

local I = vis.modes.INSERT
vis:unmap(I, '<C- >')

vis:map(I, '<Tab>', function()
	local win = vis.win
	local before = (win.file.lines[win.selection.line] or ''):sub(1, win.selection.col - 1)
	if before:match('[%w_.]$') and #lsp.servers(win) > 0 then
		M.complete(true)
	else
		vis:feedkeys('<vis-insert-tab>')
	end
end, 'complete or insert tab')

vis:map(I, '<C- >', function()
	M.complete(true)
end, 'complete')

vis:map(I, '<C-s>', M.signature, 'signature help')

local seq, sig_timer, sig_timer_name, sig_timer_gen, sig_gen = 0, nil, nil, 0, 0

local function arm_signature()
	sig_timer_gen = sig_gen
	seq = seq + 1
	sig_timer_name = 'vis-sig-timer-' .. seq
	sig_timer = vis:communicate(sig_timer_name, 'sleep 0.05')
end

vis.events.subscribe(vis.events.PROCESS_RESPONSE, function(name, event)
	if name ~= sig_timer_name or (event ~= 'EXIT' and event ~= 'SIGNAL') then
		return
	end
	sig_timer = nil
	if sig_timer_gen ~= sig_gen then
		arm_signature()
	elseif vis.mode == I then
		M.signature()
	end
end)

vis.events.subscribe(vis.events.INPUT, function(key)
	if vis.mode == I and (key == '(' or key == ',') and vis.win.file.path then
		sig_gen = sig_gen + 1
		if not sig_timer then
			arm_signature()
		end
	end
end)

return M
