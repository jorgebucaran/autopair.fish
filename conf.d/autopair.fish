status is-interactive || exit

function _autopair_missing_closers --description 'Print the closing characters missing from $text' --argument-names text
    set --local grammar '(?sx) (?(DEFINE)
        (?<code_text>    (?: (?&code) | [)}\]] )* )
        (?<code>         (?&escape)
                       | (?&single)
                       | (?&double)
                       | (?&paren)
                       | (?&brace)
                       | (?&slice)
                       | (?&separator) (?&comment)
                       | [^(){}[\]\x27"] )
        (?<escape>       \x5c . )
        (?<single>       \x27 (?&single_text) \x27 )
        (?<single_text>  (?: (?&escape) | [^\x27] )*+ )
        (?<double>       " (?&double_text) " )
        (?<double_text>  (?: (?&escape) | (?&variable) | [^"$] )*+ )
        (?<variable>     \$ (?: (?&paren)
                              | \w++ (?: (?&index) | (?!\[) )
                              | (?![\w(]) ) )
        (?<index>        \[ (?&index_text) \] )
        (?<index_text>   (?: (?&escape) | (?&variable) | (?&double) | [^"$\]] )* )
        (?<paren>        \( (?&comment)?+ (?: (?&code) | [}\]] )*+ \) )
        (?<brace>        \{               (?: (?&code) | [)\]] )*+ \} )
        (?<slice>        \[               (?: (?&code) | [)}]  )*+ \] )
        (?<separator>    [\s;|] | && | [<>] [?&]? )
        (?<comment>      \# [^\n]* )
    )
    \G (?: \A (?&comment)? (?&code_text) )?+
    (?|   \$? (\()   (?&comment)? (?&code_text)
      |       ([{[]) (?&code_text)
      | \$\w+ (\[)   (?&index_text)
      |       (")    (?&double_text)
      |       (\x27) (?&single_text) )'

    string match --all --regex --groups-only -- $grammar "$text" |
        string replace '(' ')' |
        string replace '[' ']' |
        string replace '{' '}'
end

function _autopair_is_separator --description 'Test if a character ends a word' --argument-names character next
    switch "$character"
        case '' ' ' \t \n ';' '|' '<' '>'
            true
        case '&'
            _autopair_is_separator "$next"
        case '*'
            false
    end
end

function _autopair_drop_right --description 'Drop $count characters from the end of $text' --argument-names text count
    string match --regex --groups-only -- "(?s)^(.*).{$count}\z" "$text" | string collect
end

function _autopair_handle_insertion --description 'Close a pair, or move past a closing character' --argument-names left right old_line
    set --local line "$left$right"
    set --local old_left (_autopair_drop_right "$old_line" (string length -- "$right"))
    set --local left_closers (_autopair_missing_closers "$left")
    set --local old_left_closers (_autopair_missing_closers "$old_left")

    set right (string split --no-empty '' -- "$right")

    if test (count $left_closers) -gt (count $old_left_closers)
        if _autopair_is_separator $right[1..2] ||
                test "$right[1]" = "$old_left_closers[-1]"
            if ! contains -- $left_closers[-1] $right ||
                    test (count (_autopair_missing_closers "$line")) -gt \
                        (count (_autopair_missing_closers "$old_line"))
                set --prepend right $left_closers[-1]
            end
        end
    else if test (count $left_closers) -lt (count $old_left_closers)
        if test "$right[1]" = "$old_left_closers[-1]"
            set --erase right[1]
        end
    end

    printf %s "$left" $right
end

function _autopair_handle_deletion --description 'Delete both characters of an empty pair' --argument-names left right old_line
    set --local old_left (_autopair_drop_right "$old_line" (string length -- "$right"))
    set --local left_closers (_autopair_missing_closers "$left")
    set --local old_left_closers (_autopair_missing_closers "$old_left")

    set right (string split --no-empty '' -- "$right")

    while test (count $old_left_closers) -gt (count $left_closers) &&
            test "$right[1]" = "$old_left_closers[-1]"
        set --erase old_left_closers[-1]
        set --erase right[1]
    end

    printf %s "$left" $right
end

function _autopair_handle_complete --description 'Take out the closing characters before Tab completes' --argument-names left right token
    set --local closers

    if test (count (_autopair_missing_closers "$left$right")) -eq \
            (math (count (_autopair_missing_closers "$left")) - (string length -- "$right"))
        switch "$right"
            case '"*'
                if set --local variable (string match --regex -- '\x5c*\$\w*\z' "$left")
                    if complete --do-complete $variable | string length --quiet
                        set closers $right
                        set right
                    end
                end
            case '}*'
                if _autopair_missing_closers "$token" | string length --quiet
                    set closers $right
                    set right
                end
        end
    end

    string join0 -- "$left$right" $closers
end

function _autopair_handle_completion --description 'Put back the closing characters Tab took out' --argument-names left right old_line closers
    if test (count (_autopair_missing_closers "$left$right")) -lt \
            (count (_autopair_missing_closers "$old_line"))
        set closers (string sub --start 2 -- "$closers")
    end

    printf %s "$left" $closers "$right"
end

function _autopair_handle_set_line --description 'Remember the line before a key changes it' --argument-names left right
    printf %s "$left" "$right"
end

function _autopair_dispatch --description "Run a message's handler on the command line" --argument-names message
    commandline --search-field >/dev/null && return

    set --local token
    set --local left
    set --local right

    switch $message
        case insertion
            commandline --showing-suggestion && return
        case complete
            commandline --paging-mode && return
            set token "$(commandline --current-token --cut-at-cursor)"
        case completion
            commandline --paging-mode && return
    end

    set --local cursor (commandline --cursor)

    string match --quiet --regex -- "(?s)^(?<left>.{$cursor})(?<right>.*)\n\z" (
        commandline | string collect --no-trim-newlines
    )

    set --global _autopair_model (
        _autopair_handle_$message "$left" "$right" $token $_autopair_model |
            string split0
    )

    if test "$_autopair_model[1]" != "$left$right"
        commandline --replace -- "$_autopair_model[1]"
        commandline --cursor $cursor
    end
end

function _autopair_erase_key_bindings --description 'Erase the key bindings autopair added'
    bind --user | while read --tokenize --list tokens
        argparse --stop-nonopt M= m= -- $tokens[2..] || continue
        string match --quiet -- '_autopair_*' $argv[2..] || continue
        bind --erase $argv_opts $argv[1]
    end
end

function _autopair_undo_group --description 'Print commands that run as one undo step'
    printf '%s\n' begin-undo-group $argv end-undo-group
end

function _autopair_key_bindings --description "Bind autopair's keys" --on-event fish_prompt
    set --local mode insert
    set --local presets "$(bind --preset --mode insert)"

    if test -z "$presets"
        set mode default
        set presets "$(bind --preset --mode default)"
    end

    test "$presets" = "$_autopair_presets" && return

    set --global _autopair_presets $presets

    _autopair_erase_key_bindings

    for key in '(' '[' '{' '"' "'" ')' ']' '}'
        bind --user --mode $mode $key &>/dev/null && continue
        bind --mode $mode $key (_autopair_undo_group \
            '_autopair_dispatch set_line' self-insert '_autopair_dispatch insertion')
    end

    string split \n -- $presets | while read --tokenize --list tokens
        argparse --stop-nonopt preset M= -- $tokens[2..] || continue

        set --query argv[1] || continue
        set --local key $argv[1]
        set --local commands $argv[2..]

        bind --user --mode $mode $key &>/dev/null && continue

        switch "$commands"
            case 'complete*'
                bind --mode $mode $key (_autopair_undo_group \
                    '_autopair_dispatch complete' $commands '_autopair_dispatch completion')
            case '*delete*' '*kill*'
                bind --mode $mode $key (_autopair_undo_group \
                    '_autopair_dispatch set_line' $commands '_autopair_dispatch deletion')
        end
    end
end

function _autopair_uninstall --on-event autopair_uninstall
    _autopair_erase_key_bindings
    functions --erase (functions --all | string match -- '_autopair_*')
    set --erase _autopair_model _autopair_presets
end
