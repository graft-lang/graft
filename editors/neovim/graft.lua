-- Neovim configuration for Graft (.gmbt, graft.pkg, .gmbti) using `graft lsp` + syntax fallback.
vim.filetype.add({
  extension = {
    gmbt = "gmbt",
    gmbti = "gmbti",
  },
  filename = {
    ["graft.pkg"] = "graft-manifest",
  },
})

local function setup_gmbt_syntax()
  if vim.b.current_syntax then
    return
  end

  local cmds = {
    -- Keywords
    [[syntax keyword gmbtControl if else match for in while loop break continue return raise try catch noraise defer errdefer guard]],
    [[syntax keyword gmbtDecl fn pub priv struct enum trait impl type suberror let mut const extern extend test async nocancel using given with where as is]],
    [[syntax keyword gmbtConst true false self]],
    -- Sealed intrinsic traits and type-level operators
    [[syntax keyword gmbtIntrinsicTrait Tuple NamedTuple Label]],
    [[syntax keyword gmbtBuiltinType CompileError LabelEq LabelLt LabelConcat LabelStripPrefix LabelSplitOnce FromStruct All AllDistinct TypeEq Fn]],
    -- Bare attributes first, then package macro attributes, then built-in Graft directives
    [[syntax match gmbtBareAttr /#\h\w*\(\.\h\w*\)*/]],
    [[syntax match gmbtGraftAttr /#@\h\w*\(\.\h\w*\)\+/]],
    [[syntax match gmbtGraftDirective /#@\?graft\.\(monomorph\|erased\|phantom\|specialize\|decl_elab\|body_elab\|term_elab\|ide_elab\|export_mbt\|fast_path\|subset_op\|intrinsic\)\>/]],
    -- Qualified and unqualified macro invocations
    [[syntax match gmbtMacroExpr /\(@\h\w*\(\.\h\w*\)\+\|\<\(try\>\)\@![a-z_][a-zA-Z0-9_]*\)!\([ \t]*[(\[{]\)\@=/]],
    -- Compile-time `#inline match` (strictly same-line)
    [[syntax match gmbtInlineMatch /#inline[ \t]\+match\>/]],
    -- Named Tuples: `#()`, `#(a : Int)`, `#(a = 1, b = "x")`, `#(a~, b~)`, `#(..r, age = 35)`, `#(name~, ..)`
    [[syntax match gmbtNamedTupleDelim /#(/]],
    [[syntax match gmbtPunField /\<[a-z_][a-zA-Z0-9_]*\~/]],
    -- Standard strings and chars
    [[syntax region gmbtString start=/b\?"/ skip=/\\./ end=/"/]],
    [[syntax region gmbtChar start=/b\?'/ skip=/\\./ end=/'/]],
    -- Tagged and multiline strings (`@pkg.tag$"..."`, `c"..."`, `@pkg.tag$|...`, `tag#|...`, `$|...`)
    [[syntax region gmbtTaggedQuoted start=/\(@\h\w*\(\.\h\w*\)*\.\h\w*\$\?\|\<\(b"\)\@![a-z_][a-zA-Z0-9_]*\$\?\)"/ skip=/\\./ end=/"/]],
    [[syntax match gmbtTaggedString /\(@\h\w*\(\.\h\w*\)*\.\)\?\h\w*\(\$|\|#|\).*$/]],
    [[syntax match gmbtMultilineString /^\s*\(\$|\|#|\).*$/]],
    -- Types, numbers, and operators
    [[syntax match gmbtType /\<[A-Z][a-zA-Z0-9_]*\>/]],
    [[syntax match gmbtNumber /\<\(0[xX][0-9a-fA-F_]\+\|0[bB][01_]\+\|0[oO][0-7_]\+\|[0-9][0-9_]*\(\.[0-9_]\+\)\?\([eE][+-]\?[0-9]\+\)\?\)\(UL\|L\|U\|F\|f\)\?\>/]],
    [[syntax match gmbtOperator /\(|>\|<|\|::\|->\|=>\|\.\.\.\|\.\.=\|\.\.<\|\.\.\|==\|!=\|<=\|>=\|&&\|||\|<<\|>>\|+=\|-=\|\*=\|\/=\|%=\|\~\)/]],
    -- Comments (`//`, `///`, `///|`)
    [[syntax match gmbtComment /\/\/.*$/]],
    [[syntax match gmbtDocComment /\/\/\/.*$/]],
    [[syntax match gmbtSeparator /\/\/\/|\s*$/]],
    -- Highlight links
    [[highlight default link gmbtControl Conditional]],
    [[highlight default link gmbtDecl Keyword]],
    [[highlight default link gmbtConst Boolean]],
    [[highlight default link gmbtIntrinsicTrait Special]],
    [[highlight default link gmbtBuiltinType Type]],
    [[highlight default link gmbtInlineMatch PreProc]],
    [[highlight default link gmbtGraftDirective PreProc]],
    [[highlight default link gmbtGraftAttr PreProc]],
    [[highlight default link gmbtMacroExpr Macro]],
    [[highlight default link gmbtBareAttr PreProc]],
    [[highlight default link gmbtNamedTupleDelim Delimiter]],
    [[highlight default link gmbtPunField Identifier]],
    [[highlight default link gmbtTaggedQuoted String]],
    [[highlight default link gmbtTaggedString String]],
    [[highlight default link gmbtMultilineString String]],
    [[highlight default link gmbtString String]],
    [[highlight default link gmbtChar Character]],
    [[highlight default link gmbtType Type]],
    [[highlight default link gmbtNumber Number]],
    [[highlight default link gmbtOperator Operator]],
    [[highlight default link gmbtSeparator SpecialComment]],
    [[highlight default link gmbtDocComment SpecialComment]],
    [[highlight default link gmbtComment Comment]],
  }

  for _, cmd in ipairs(cmds) do
    vim.cmd(cmd)
  end
  vim.b.current_syntax = "gmbt"
end

local function setup_graft_manifest_syntax()
  if vim.b.current_syntax then
    return
  end

  local cmds = {
    [[syntax keyword gmbtManifestKeyword macros uses as for]],
    [[syntax keyword gmbtManifestKey kind macro export_macros mbt_compat emit_style]],
    [[syntax keyword gmbtManifestBool true false]],
    [[syntax region gmbtManifestString start=/"/ skip=/\\./ end=/"/]],
    [[syntax match gmbtManifestComment /\/\/.*$/]],
    [[highlight default link gmbtManifestKeyword Keyword]],
    [[highlight default link gmbtManifestKey Identifier]],
    [[highlight default link gmbtManifestBool Boolean]],
    [[highlight default link gmbtManifestString String]],
    [[highlight default link gmbtManifestComment Comment]],
  }

  for _, cmd in ipairs(cmds) do
    vim.cmd(cmd)
  end
  vim.b.current_syntax = "graft-manifest"
end

local function setup_gmbti_syntax()
  if vim.b.current_syntax then
    return
  end

  local cmds = {
    [[syntax keyword gmbtiKeyword package import pub priv fn struct enum trait impl type suberror const let match using where with as extend async nocancel erased assoc_trait gat_trait assoc_impl gat_impl match_type type_alias hkt_trait hkt_impl export_macros monomorph specialize symbols fast_path subset_op match_app item_meta hash macro_meta var key dict static method mangled free meta]],
    [[syntax keyword gmbtiConst true false self]],
    [[syntax keyword gmbtiIntrinsic Tuple NamedTuple Label CompileError LabelEq LabelLt LabelConcat LabelStripPrefix LabelSplitOnce FromStruct All AllDistinct TypeEq Fn]],
    [[syntax match gmbtiAttr /#\h\w*\(\.\h\w*\)*/]],
    [[syntax match gmbtiGraftAttr /#@\h\w*\(\.\h\w*\)\+/]],
    [[syntax region gmbtiString start=/"/ skip=/\\./ end=/"/]],
    [[syntax match gmbtiType /\<[A-Z][a-zA-Z0-9_]*\>/]],
    [[syntax match gmbtiNumber /\<\(0[xX][0-9a-fA-F_]\+\|[0-9][0-9_]*\(\.[0-9_]\+\)\?\)\>/]],
    [[syntax match gmbtiOperator /\(::\|->\|=>\|\.\.\|#\|?\|!\|\~\|=\)/]],
    [[syntax match gmbtiComment /\/\/.*$/]],
    [[syntax match gmbtiDocComment /\/\/\/.*$/]],
    [[highlight default link gmbtiKeyword Keyword]],
    [[highlight default link gmbtiConst Boolean]],
    [[highlight default link gmbtiIntrinsic Special]],
    [[highlight default link gmbtiAttr PreProc]],
    [[highlight default link gmbtiGraftAttr PreProc]],
    [[highlight default link gmbtiString String]],
    [[highlight default link gmbtiType Type]],
    [[highlight default link gmbtiNumber Number]],
    [[highlight default link gmbtiOperator Operator]],
    [[highlight default link gmbtiDocComment SpecialComment]],
    [[highlight default link gmbtiComment Comment]],
  }

  for _, cmd in ipairs(cmds) do
    vim.cmd(cmd)
  end
  vim.b.current_syntax = "gmbti"
end

local function open_graft_scratch_vsplit(title, filetype, text)
  local lines = vim.split(text or "", "\n", { plain = true })
  local existing_buf = vim.fn.bufnr(title)
  local buf
  if existing_buf ~= -1 and vim.api.nvim_buf_is_valid(existing_buf) then
    buf = existing_buf
  else
    buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_name(buf, title)
  end
  vim.bo[buf].buftype = "nofile"
  vim.bo[buf].bufhidden = "wipe"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = filetype

  local existing_win = vim.fn.bufwinid(buf)
  if existing_win == -1 then
    vim.cmd("vertical rightbelow sbuffer " .. buf)
  else
    vim.api.nvim_set_current_win(existing_win)
  end
end

local graft_mbt_style = "pretty"
local graft_last_mbt_req = nil

local function sanitize_single_line_note(note)
  return (note:gsub("\r\n", " "):gsub("[\r\n]", " "))
end

local function strip_generated_banner_line(code)
  if type(code) ~= "string" then
    return ""
  end
  if vim.startswith(code, "// Generated by graft") then
    local rest = code:gsub("^[^\n]*\n?", "", 1)
    rest = rest:gsub("^\r?\n", "", 1)
    return rest
  end
  return code
end

local function format_generated_mbt_result(res)
  if type(res) ~= "table" then
    return "// No generated .mbt result returned by graft lsp."
  end
  local scope = (type(res.scope) == "string" and res.scope ~= "") and res.scope or "file"
  local style = (type(res.style) == "string" and res.style ~= "") and res.style or graft_mbt_style
  local item_name = (type(res.itemName) == "string" and res.itemName ~= "") and res.itemName or nil
  local label = item_name and (scope .. ": " .. item_name) or scope
  local mappings = type(res.mappingCount) == "number" and res.mappingCount or 0
  local synthesized = type(res.synthesizedCount) == "number" and res.synthesizedCount or 0
  local lines = {
    string.format(
      "// Graft generated .mbt (%s; style=%s; mappings=%d, synthesized=%d)",
      label,
      style,
      mappings,
      synthesized
    ),
  }
  if type(res.infoNotes) == "table" then
    for _, note in ipairs(res.infoNotes) do
      if type(note) == "string" then
        table.insert(lines, "// Info: " .. sanitize_single_line_note(note))
      end
    end
  end
  local raw_code = type(res.code) == "string" and res.code or ""
  local code = strip_generated_banner_line(raw_code)
  if code == "" then
    table.insert(lines, "// (no generated .mbt output for this range)")
    return table.concat(lines, "\n")
  end
  return table.concat(lines, "\n") .. "\n\n" .. code
end

local function format_cambium_report(lines, title, report)
  if type(report) ~= "table" then
    return
  end
  table.insert(
    lines,
    string.format(
      "%s: %s (initialized=%s, stale=%s, durability=%s, verifiedAt=%s, changedAt=%s)",
      title,
      tostring(report.query or "<unknown>"),
      tostring(report.initialized or false),
      tostring(report.stale or false),
      tostring(report.durability or "Low"),
      tostring(report.verifiedAt or 0),
      tostring(report.changedAt or 0)
    )
  )
  if type(report.reason) == "string" and report.reason ~= "" then
    table.insert(lines, "  reason: " .. sanitize_single_line_note(report.reason))
  end
  local deps = type(report.deps) == "table" and report.deps or {}
  if #deps == 0 then
    table.insert(lines, "  deps: (none)")
  else
    table.insert(lines, string.format("  deps (%d):", #deps))
    for _, d in ipairs(deps) do
      if type(d) == "table" then
        table.insert(
          lines,
          string.format(
            "    - %s [durability=%s, changedAt=%s, stale=%s]",
            tostring(d.label or "<dep>"),
            tostring(d.durability or "Low"),
            tostring(d.changedAt or 0),
            tostring(d.stale or false)
          )
        )
      end
    end
  end
end

local function format_cambium_result(res)
  if type(res) ~= "table" then
    return "// No Cambium query graph result returned by graft lsp."
  end
  local lines = {
    string.format(
      "// Graft Cambium Query Graph (rev=%s; uri=%s; pkgDir=%s)",
      tostring(res.revision or 0),
      tostring(res.uri or ""),
      tostring(res.pkgDir or "")
    ),
    "",
  }
  if type(res.stats) == "table" then
    table.insert(lines, "stats:")
    local keys = {
      "recomputations",
      "cache_hits",
      "durability_skips",
      "deep_verifications",
      "early_cutoffs",
      "input_changes",
      "cancellations",
      "cycle_recoveries",
      "fixpoint_iterations",
      "sweeps",
    }
    for _, k in ipairs(keys) do
      table.insert(lines, string.format("  %-19s : %s", k, tostring(res.stats[k] or 0)))
    end
    table.insert(lines, "")
  end
  format_cambium_report(lines, "item_tree", res.item_tree)
  table.insert(lines, "")
  format_cambium_report(lines, "pkg_skeleton", res.pkg_skeleton)
  return table.concat(lines, "\n")
end

local function get_graft_client(bufnr)
  local clients = vim.lsp.get_clients({ bufnr = bufnr, name = "graft-lsp" })
  return clients[1]
end

local function request_graft_mbt(bufnr, params, title)
  local client = get_graft_client(bufnr)
  if not client then
    vim.notify("graft-lsp is not attached to this buffer", vim.log.levels.WARN)
    return
  end
  local req_params = vim.deepcopy(params)
  if not req_params.style then
    req_params.style = graft_mbt_style
  end
  graft_last_mbt_req = { bufnr = bufnr, params = req_params, title = title }
  client:request("graft/viewGeneratedMbt", req_params, function(err, result)
    if err then
      vim.notify("graft/viewGeneratedMbt failed: " .. tostring(err.message or err), vim.log.levels.ERROR)
      return
    end
    vim.schedule(function()
      open_graft_scratch_vsplit(title, "moonbit", format_generated_mbt_result(result))
    end)
  end, bufnr)
end

local function request_graft_cst(bufnr, params)
  local client = get_graft_client(bufnr)
  if not client then
    vim.notify("graft-lsp is not attached to this buffer", vim.log.levels.WARN)
    return
  end
  client:request("graft/viewSyntaxTree", params, function(err, result)
    if err then
      vim.notify("graft/viewSyntaxTree failed: " .. tostring(err.message or err), vim.log.levels.ERROR)
      return
    end
    local kind = (type(result) == "table" and type(result.kind) == "string" and result.kind ~= "")
      and result.kind
      or "Root"
    local err_count = (type(result) == "table" and type(result.errorCount) == "number")
      and result.errorCount
      or 0
    local header = string.format("// Graft CST (%s; errors=%d)\n\n", kind, err_count)
    local body = (type(result) == "table" and type(result.tree) == "string") and result.tree or ""
    vim.schedule(function()
      open_graft_scratch_vsplit("[Graft Syntax Tree]", "text", header .. body)
    end)
  end, bufnr)
end

local function request_graft_cambium(bufnr, params)
  local client = get_graft_client(bufnr)
  if not client then
    vim.notify("graft-lsp is not attached to this buffer", vim.log.levels.WARN)
    return
  end
  client:request("graft/inspectCambium", params, function(err, result)
    if err then
      vim.notify("graft/inspectCambium failed: " .. tostring(err.message or err), vim.log.levels.ERROR)
      return
    end
    vim.schedule(function()
      open_graft_scratch_vsplit("[Graft Cambium Query Graph]", "text", format_cambium_result(result))
    end)
  end, bufnr)
end

local function utf8_char_end_byte(line, byte_idx_0)
  local b = line:byte(byte_idx_0 + 1)
  if not b then
    return #line
  end
  local width = (b >= 0xF0 and 4) or (b >= 0xE0 and 3) or (b >= 0xC0 and 2) or 1
  return math.min(#line, byte_idx_0 + width)
end

local function byte_col_to_lsp_col(line, byte_col, offset_encoding)
  local enc = offset_encoding or "utf-16"
  local col = math.max(0, math.min(#line, byte_col))
  if enc == "utf-8" then
    return col
  end
  if vim.fn.has("nvim-0.11") == 1 then
    return vim.str_utfindex(line, enc, col, false)
  end
  local utf32, utf16 = vim.str_utfindex(line, col)
  if enc == "utf-32" then
    return utf32
  end
  return utf16
end

local function client_offset_encoding(bufnr)
  local client = get_graft_client(bufnr)
  return (client and client.offset_encoding) or "utf-16"
end

local function lsp_range_from_cmd_opts(bufnr, opts)
  local enc = client_offset_encoding(bufnr)
  local s_pos = vim.fn.getpos("'<")
  local e_pos = vim.fn.getpos("'>")
  if opts.range == 2 and s_pos[2] == opts.line1 and e_pos[2] == opts.line2 then
    local start_line = math.max(0, s_pos[2] - 1)
    local start_line_text = vim.api.nvim_buf_get_lines(bufnr, start_line, start_line + 1, false)[1] or ""
    local start_col = byte_col_to_lsp_col(start_line_text, math.max(0, s_pos[3] - 1), enc)
    local end_line = math.max(0, e_pos[2] - 1)
    local end_line_text = vim.api.nvim_buf_get_lines(bufnr, end_line, end_line + 1, false)[1] or ""
    local end_byte = utf8_char_end_byte(end_line_text, math.max(0, e_pos[3] - 1))
    local end_col = byte_col_to_lsp_col(end_line_text, end_byte, enc)
    return {
      start = { line = start_line, character = start_col },
      ["end"] = { line = end_line, character = end_col },
    }
  end
  local start_line = math.max(0, opts.line1 - 1)
  local end_line = math.max(0, opts.line2 - 1)
  local end_line_text = vim.api.nvim_buf_get_lines(bufnr, end_line, end_line + 1, false)[1] or ""
  return {
    start = { line = start_line, character = 0 },
    ["end"] = { line = end_line, character = byte_col_to_lsp_col(end_line_text, #end_line_text, enc) },
  }
end

if vim.lsp.commands then
  vim.lsp.commands["graft.viewGeneratedMbt"] = function(command, ctx)
    local arg = command.arguments and command.arguments[1]
    if type(arg) == "string" then
      arg = { uri = arg, scope = "auto" }
    end
    if type(arg) ~= "table" or not arg.uri then
      return
    end
    local bufnr = (ctx and ctx.bufnr) or vim.api.nvim_get_current_buf()
    request_graft_mbt(bufnr, arg, "[Graft Generated .mbt]")
  end

  vim.lsp.commands["graft.viewSyntaxTree"] = function(command, ctx)
    local arg = command.arguments and command.arguments[1]
    if type(arg) == "string" then
      arg = { uri = arg }
    end
    if type(arg) ~= "table" or not arg.uri then
      return
    end
    local bufnr = (ctx and ctx.bufnr) or vim.api.nvim_get_current_buf()
    request_graft_cst(bufnr, arg)
  end

  vim.lsp.commands["graft.inspectCambium"] = function(command, ctx)
    local arg = command.arguments and command.arguments[1]
    if type(arg) == "string" then
      arg = { uri = arg }
    end
    if type(arg) ~= "table" or not arg.uri then
      return
    end
    local bufnr = (ctx and ctx.bufnr) or vim.api.nvim_get_current_buf()
    request_graft_cambium(bufnr, arg)
  end
end

vim.api.nvim_create_autocmd("FileType", {
  pattern = "graft-manifest",
  callback = function(ev)
    vim.bo[ev.buf].commentstring = "// %s"
    vim.bo[ev.buf].tabstop = 2
    vim.bo[ev.buf].shiftwidth = 2
    vim.bo[ev.buf].expandtab = true
    setup_graft_manifest_syntax()
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  pattern = "gmbti",
  callback = function(ev)
    vim.bo[ev.buf].commentstring = "// %s"
    vim.bo[ev.buf].tabstop = 2
    vim.bo[ev.buf].shiftwidth = 2
    vim.bo[ev.buf].expandtab = true
    setup_gmbti_syntax()
  end,
})

vim.api.nvim_create_autocmd("FileType", {
  pattern = "gmbt",
  callback = function(ev)
    vim.bo[ev.buf].commentstring = "// %s"
    vim.bo[ev.buf].tabstop = 2
    vim.bo[ev.buf].shiftwidth = 2
    vim.bo[ev.buf].expandtab = true

    setup_gmbt_syntax()

    vim.api.nvim_buf_create_user_command(ev.buf, "GraftViewItemMbt", function(opts)
      local uri = vim.uri_from_bufnr(ev.buf)
      local style = opts.bang and "compact" or graft_mbt_style
      if opts.range > 0 then
        request_graft_mbt(ev.buf, {
          uri = uri,
          scope = "auto",
          style = style,
          range = lsp_range_from_cmd_opts(ev.buf, opts),
        }, "[Graft Generated .mbt (Item/Selection)]")
      else
        local cursor = vim.api.nvim_win_get_cursor(0)
        local cur_line = cursor[1] - 1
        local cur_text = vim.api.nvim_buf_get_lines(ev.buf, cur_line, cur_line + 1, false)[1] or ""
        local cur_col = byte_col_to_lsp_col(cur_text, cursor[2], client_offset_encoding(ev.buf))
        request_graft_mbt(ev.buf, {
          uri = uri,
          scope = "item",
          style = style,
          position = { line = cur_line, character = cur_col },
        }, "[Graft Generated .mbt (Item/Selection)]")
      end
    end, { bang = true, range = true, desc = "View generated .mbt for current item or visual selection (! for compact)" })

    vim.api.nvim_buf_create_user_command(ev.buf, "GraftViewMbt", function(opts)
      local uri = vim.uri_from_bufnr(ev.buf)
      local style = opts.bang and "compact" or graft_mbt_style
      request_graft_mbt(ev.buf, {
        uri = uri,
        scope = "file",
        style = style,
      }, "[Graft Generated .mbt (File)]")
    end, { bang = true, desc = "View full generated _gmbt_*.mbt file (! for compact)" })

    vim.api.nvim_buf_create_user_command(ev.buf, "GraftToggleMbtStyle", function()
      graft_mbt_style = (graft_mbt_style == "compact") and "pretty" or "compact"
      vim.notify("Graft preview style: " .. graft_mbt_style, vim.log.levels.INFO)
      if graft_last_mbt_req and vim.api.nvim_buf_is_valid(graft_last_mbt_req.bufnr) then
        local next_params = vim.deepcopy(graft_last_mbt_req.params)
        next_params.style = graft_mbt_style
        request_graft_mbt(graft_last_mbt_req.bufnr, next_params, graft_last_mbt_req.title)
      end
    end, { desc = "Toggle Graft generated .mbt preview style between pretty and compact" })

    vim.api.nvim_buf_create_user_command(ev.buf, "GraftViewCst", function(opts)
      local params = { uri = vim.uri_from_bufnr(ev.buf) }
      if opts.range > 0 then
        params.range = lsp_range_from_cmd_opts(ev.buf, opts)
      end
      request_graft_cst(ev.buf, params)
    end, { range = true, desc = "View lossless coppice CST for file or visual selection" })

    vim.api.nvim_buf_create_user_command(ev.buf, "GraftInspectCambium", function()
      request_graft_cambium(ev.buf, { uri = vim.uri_from_bufnr(ev.buf) })
    end, { desc = "Inspect Cambium incremental query graph for current file" })

    vim.api.nvim_buf_create_user_command(ev.buf, "GraftOpenGeneratedMbtFile", function()
      local client = get_graft_client(ev.buf)
      if not client then
        vim.notify("graft-lsp is not attached to this buffer", vim.log.levels.WARN)
        return
      end
      local cursor = vim.api.nvim_win_get_cursor(0)
      local cur_line = cursor[1] - 1
      local cur_text = vim.api.nvim_buf_get_lines(ev.buf, cur_line, cur_line + 1, false)[1] or ""
      local cur_col = byte_col_to_lsp_col(cur_text, cursor[2], client_offset_encoding(ev.buf))
      client:request("graft/viewGeneratedMbt", {
        uri = vim.uri_from_bufnr(ev.buf),
        scope = "item",
        style = graft_mbt_style,
        position = { line = cur_line, character = cur_col },
      }, function(err, result)
        if err then
          vim.notify("graft/viewGeneratedMbt failed: " .. tostring(err.message or err), vim.log.levels.ERROR)
          return
        end
        local out_uri = type(result) == "table" and result.outUri or nil
        if type(out_uri) ~= "string" or out_uri == "" then
          vim.notify("No generated _gmbt_*.mbt file available yet.", vim.log.levels.INFO)
          return
        end
        local target_path = vim.uri_to_fname(out_uri)
        local target_range = type(result.generatedRanges) == "table" and result.generatedRanges[1] or nil
        vim.schedule(function()
          vim.cmd("vertical rightbelow split " .. vim.fn.fnameescape(target_path))
          if type(target_range) == "table" and type(target_range.start) == "table" then
            local row = (target_range.start.line or 0) + 1
            local col = target_range.start.character or 0
            pcall(vim.api.nvim_win_set_cursor, 0, { row, col })
            vim.cmd("normal! zz")
          end
        end)
      end, ev.buf)
    end, { desc = "Open lowered _gmbt_*.mbt file at current item" })

    if vim.fn.executable("graft") ~= 1 then
      return
    end
    local root = vim.fs.root(ev.buf, { "moon.mod", "moon.work", ".git" })
      or vim.fn.getcwd()
    vim.lsp.start({
      name = "graft-lsp",
      cmd = { "graft", "lsp" },
      root_dir = root,
      reuse_client = function(client, config)
        return client.name == config.name and client.config.root_dir == config.root_dir
      end,
    })
  end,
})
