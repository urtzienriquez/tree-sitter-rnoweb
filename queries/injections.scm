; 1. Dynamic Engine Injection (e.g., engine="python" or engine="bash")
((rchunk
    (renv_sig_options
        (renv_key_pair
            key: (renv_key) @_key
            value: (renv_val) @injection.language))
    (renv_content) @injection.content)
 (#eq? @_key "engine")
 (#strip! @injection.language "\""))

; Fallback R Content Injection (matches when no specific engine is set)
((rchunk
    (renv_content) @injection.content)
 (#set! injection.language "r")
 (#set! injection.combined))

; Inline R Expressions (Sexpr: its code, a child of the latex around it)
((latex
    (renv_content) @injection.content)
 (#set! injection.language "r"))

; LaTeX Content Injection
([
  (latex)
  (latex_comment)
] @injection.content
 (#set! injection.language "latex"))
