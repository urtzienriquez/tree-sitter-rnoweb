-- What the injected parsers read: the LaTeX around \Sexpr{} (whole, without the R code) and each
-- \Sexpr's R code. With this repository's parser and queries, and Neovim's latex and r parsers:
--
--   tree-sitter build -o build/rnoweb.so && nvim --headless --clean -l test/injections.lua build/rnoweb.so
--
-- (the latex and r parsers: Neovim's, in its data folder's site/parser/, or $LATEX_PARSER and $R_PARSER)

local here = vim.fs.dirname(vim.fs.normalize(debug.getinfo(1, "S").source:sub(2)))
local site = vim.fn.stdpath("data") .. "/site/parser/"
vim.treesitter.language.add("rnoweb", { path = assert(arg[1], "the parser to test: build/rnoweb.so") })
vim.treesitter.language.add("latex", { path = vim.env.LATEX_PARSER or site .. "latex.so" })
vim.treesitter.language.add("r", { path = vim.env.R_PARSER or site .. "r.so" })
vim.treesitter.query.set("rnoweb", "injections", table.concat(vim.fn.readfile(here .. "/../queries/injections.scm"), "\n"))

-- The injected trees of `source`: { latex = { nodes of interest }, r = { each tree's text and errors } }.
local function injected(source)
  local parser = vim.treesitter.get_string_parser(source, "rnoweb")
  parser:parse(true)
  local out = { latex = {}, r = {} }
  local latex, r = parser:children().latex, parser:children().r
  for _, tree in pairs(latex and latex:trees() or {}) do
    local function walk(node)
      local kind = node:missing() and "missing" or node:type()
      if vim.tbl_contains({ "ERROR", "missing", "inline_formula", "displayed_equation", "math_environment" }, kind) then
        table.insert(out.latex, { kind = kind, text = vim.treesitter.get_node_text(node, source) })
      end
      for child in node:iter_children() do
        walk(child)
      end
    end
    walk(tree:root())
  end
  for _, tree in pairs(r and r:trees() or {}) do
    table.insert(out.r, { text = vim.treesitter.get_node_text(tree:root(), source), error = tree:root():has_error() })
  end
  return out
end

local function kinds(list)
  return vim.tbl_map(function(n) return n.kind end, list)
end

local failed = 0
local function case(name, source, check)
  local ok, err = pcall(check, injected(source))
  print((ok and "ok    " or "FAIL  ") .. name .. (ok and "" or ("\n      " .. tostring(err))))
  failed = failed + (ok and 0 or 1)
end

case("a formula around a \\Sexpr stays whole", [[
grassland sites held \Sexpr{more("g")}\% more ($p \Sexpr{pval(co["g", "Pr(>|z|)"])}$), whereas shrubland did not ($p \Sexpr{pval(co["s", "Pr(>|z|)"])}$; Figure~\ref{fig:habitat}).
]], function(t)
  assert(vim.deep_equal(kinds(t.latex), { "inline_formula", "inline_formula" }), vim.inspect(t.latex))
  assert(t.latex[1].text:find("^%$p \\Sexpr"), t.latex[1].text)
end)

case("a formula of a \\Sexpr alone is a formula, not \"$$\"", [[
median relative bias $\Sexpr{cq("F", "Fec", 1)}$\%) and $\Sexpr{cq("F", "Life", 1)}$\%), but $+\Sexpr{cq("M", "Rep", 1)}$\%).
]], function(t)
  assert(vim.deep_equal(kinds(t.latex), { "inline_formula", "inline_formula", "inline_formula" }), vim.inspect(t.latex))
end)

case("the R code's $ is never LaTeX's", [[
The 95th percentile was \Sexpr{subset(d, x > 1)$pct95} and then $a + b$ follows, and \Sexpr{d$x}.
]], function(t)
  assert(vim.deep_equal(kinds(t.latex), { "inline_formula" }), vim.inspect(t.latex))
  assert(t.latex[1].text == "$a + b$", t.latex[1].text)
end)

case("an environment around a \\Sexpr stays whole", [[
\begin{align}
  r &\leq \Sexpr{r2(r_buy)}
\end{align}
]], function(t)
  assert(vim.deep_equal(kinds(t.latex), { "math_environment" }), vim.inspect(t.latex))
end)

case("each \\Sexpr's code is R of its own", [[
One \Sexpr{subset(d, x > 1)$pct95}, two $\Sexpr{pval(co["g", "Pr(>|z|)"])}$, three \Sexpr{more("g")}.
]], function(t)
  local texts = vim.tbl_map(function(r) return r.text end, t.r)
  table.sort(texts)
  assert(vim.deep_equal(texts, { 'more("g")', 'pval(co["g", "Pr(>|z|)"])', "subset(d, x > 1)$pct95" }), vim.inspect(t.r))
  for _, r in ipairs(t.r) do
    assert(not r.error, "R error in " .. r.text)
  end
end)

print(failed == 0 and "all passed" or (failed .. " failed"))
vim.cmd(failed == 0 and "qa!" or "cq!")
