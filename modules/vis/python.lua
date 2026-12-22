local lspc = require('plugins/vis-lspc')
local fmt = require('fmt')
local lint = require('lint')

local function sh(s)
	return "'" .. s:gsub("'", "'\\''") .. "'"
end

lspc.ls_map.python = {
	name = 'basedpyright',
	cmd = 'basedpyright-langserver --stdio',
	roots = { 'pyproject.toml', 'setup.py', 'setup.cfg', 'requirements.txt' },
	settings = { basedpyright = { analysis = { typeCheckingMode = 'standard' } } },
}

fmt.by_ext.py = function(path)
	return 'ruff format --stdin-filename ' .. sh(path) .. ' -'
end

lint.by_ext.py = function(path)
	return {
		key = 'ruff:' .. path,
		cmd = 'ruff check --output-format=concise --no-fix --quiet ' .. sh(path) .. ' 2>/dev/null',
		owns = function(p)
			return p == path
		end,
		parse = function(line)
			local file, l, col, code, msg = line:match('^(.-):(%d+):(%d+): (%S+) (.*)$')
			if file then
				return path, {
					line = tonumber(l),
					col = tonumber(col),
					severity = code:match('^E9') and 1 or 2,
					message = (msg:gsub('^%[%*%] ', '')),
					source = 'ruff ' .. code,
				}
			end
		end,
	}
end
