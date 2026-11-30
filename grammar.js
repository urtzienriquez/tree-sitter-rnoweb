const sepBy1 = (rule, sep) => seq(rule, repeat(seq(sep, rule)));

module.exports = grammar({
    name: 'rnoweb',

    extras: $ => [/\s/],

    externals: $ => [
        $._latex_word,
        $.command_name,
        $.renv_sig_beg,
        $.renv_sig_end,
        $.renv_content,
        $.latex_comment,
    ],

    rules: {
        source_file: $ =>
            repeat(
                choice(
                    $.latex,
                    $.rchunk,
                )
            ),

        rchunk: $ =>
            seq(
                $.renv_sig_beg,
                optional($.renv_sig_options),
                $.renv_sig_end,
                optional($.renv_content),
                '@'
            ),

        _rinline: $ =>
            seq(
                field("Sexpr", $.command_name),
                "{",
                optional(alias(/[^}]+/, $.renv_content)),
                '}',
            ),

        renv_sig_options: $ =>
            choice(
                field("options", $._renv_options),
                seq(
                    field("label", alias($.renv_key, $.renv_label)),
                    optional(seq(",", field("options", $._renv_options)))
                ),
            ),

        _renv_options: $ =>
            sepBy1(choice(
                $.renv_key_pair,
                prec(2, $._renv_engine)
            ), ","),

        _renv_engine: $ =>
            seq(
                "engine",
                "=",
                alias($.renv_engine_val, $.renv_engine)
            ),

        renv_engine_val: $ =>
            choice(
                seq(
                    "\"",
                    field("engine", $.renv_engine_key),
                    "\""
                ),
                seq(
                    "'",
                    field("engine", $.renv_engine_key),
                    "'"
                )
            ),

        renv_key_pair: $ =>
            seq(
                field("key", $.renv_key),
                "=",
                field("value", $.renv_val)
            ),

        renv_engine_key: $ =>
            /[a-zA-Z]+[a-zA-Z0-9]*/,

        renv_key: $ =>
            /[a-zA-Z_]+[a-zA-Z0-9_.\-]*/,

        renv_val: $ => choice(
                  /"[^"]*"/,
                  /'[^']*'/,
                  /[^,>\s]+/
                ),

        // A \Sexpr{} is part of the LaTeX around it: its name and its R code are children of the
        // latex node, which an injection leaves out, while its braces stay in. So the LaTeX parser
        // reads "($p {}$)" and "${}$" (a formula or an environment around a \Sexpr stays whole, and
        // a formula of a \Sexpr alone isn't "$$"), and never the R code (whose $ would open one)
        latex: $ =>
            prec.right(repeat1(
                choice($._latex_word, $.latex_comment, $._rinline),
            )),
    },
});
