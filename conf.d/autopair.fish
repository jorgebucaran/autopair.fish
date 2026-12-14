status is-interactive || exit

set --global _autopair_grammar '(?x) (?(DEFINE)
    (?<escape>       \x5c [\s\S] )
    (?<comment>      \# [^\n]* )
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
    (?<brace>        \{ (?: (?&code) | [)\]] )*+ \} )
    (?<slice>        \[ (?: (?&code) | [)}] )*+ \] )
    (?<blank>        [\s;|] | && | [<>] [?&]? )
    (?<code>         (?&escape) | (?&single) | (?&double) | (?&paren) | (?&brace)
                   | (?&slice) | (?&blank) (?&comment) | [^(){}[\]\x27"] )
    (?<code_text>    (?: (?&code) | [)}\]] )* )
)
\G (?: \A (?&comment)? (?&code_text) )?+
(?|   \$? (\() (?&comment)? (?&code_text)
  |       ([{[]) (?&code_text)
  | \$ \w+ (\[) (?&index_text)
  |       (") (?&double_text)
  |       (\x27) (?&single_text) )'

function _autopair_closing_characters
    for opening in (string match --all --regex --groups-only -- \
            $_autopair_grammar "$(string join '' -- $argv)")
        switch $opening
            case '('
                echo ')'
            case '['
                echo ']'
            case '{'
                echo '}'
            case '"' "'"
                echo $opening
        end
    end
end

function _autopair_is_word_end --argument-names closing character next
    set --local separators '' ' ' \t \n ';' '|' '&' '<' '>'

    switch "$character"
        case '&'
            contains -- "$next" $separators
        case '*'
            contains -- "$character" $separators $closing
    end
end

function _autopair_is_closed --argument-names closing earlier before
    set --local after $argv[4..]

    contains -- $closing ')' ']' '}'
    and contains -- $closing $after
    and test (count (_autopair_closing_characters $before $after)) \
        -le (count (_autopair_closing_characters $earlier $after))
end

function _autopair_model --argument-names message before after previous
    set --local facts $argv[5..]
    string match --quiet --all --regex -- '(?s)(?<after>.)' "$after"
    set --local open (_autopair_closing_characters $before)

    switch "$message $facts"
        case '*searching*' 'typed*suggesting*' 'complet*paging*'
        case 'typed*'
            set --local earlier
            set --local key
            string match --quiet --regex -- \
                '(?s)^(?<earlier>.*)(?<key>.)\z' "$before"
            set --local was (_autopair_closing_characters $earlier)

            if test (count $open) -lt (count $was)
                test "$after[1]" = "$key" && set --erase after[1]
            else if test (count $open) -gt (count $was)
                if _autopair_is_word_end "$was[-1]" $after
                    if ! _autopair_is_closed $open[-1] "$earlier" "$before" $after
                        set --prepend after $open[-1]
                    end
                end
            end
        case 'deleted*'
            set --local earlier
            string match --quiet --regex -- \
                "(?s)^(?<earlier>.*).{$(count $after)}\z" "$previous"
            set --local was (_autopair_closing_characters $earlier)

            while test (count $was) -gt (count $open) -a "$after[1]" = "$was[-1]"
                set --erase was[-1]
                set --erase after[1]
            end
        case 'completing*'
            set --local closed (_autopair_closing_characters $before $after)

            if test (count $closed) -lt (count $open)
                switch "$after"
                    case '"'
                        if set --local variable (string match --regex -- '\x5c*\$\w*\z' "$before")
                            if complete --do-complete $variable | string length --quiet
                                set after
                            end
                        end
                    case '}'
                        set after
                end
            end
        case 'completed*'
            test "$previous" = "$before}" && set after '}'
    end

    printf '%s' $after
end

function _autopair_command --argument-names message
    set --local line (commandline | string collect --no-trim-newlines)
    set --local cursor (commandline --cursor)
    set --local before
    set --local after

    string match --quiet --regex -- "(?s)^(?<before>.{$cursor})(?<after>.*)\n\z" $line

    set --local facts
    commandline --search-field >/dev/null && set --append facts searching
    commandline --showing-suggestion && set --append facts suggesting
    commandline --paging-mode && set --append facts paging

    set --local model (_autopair_model $message "$before" "$after" \
        "$_autopair_previous" $facts | string collect --no-trim-newlines)

    if test "$model" != "$after"
        commandline --replace -- "$before$model"
        commandline --cursor $cursor
    end
    set --global _autopair_previous "$before$after"
end

function _autopair_erase
    bind --user | while read --tokenize --list words
        argparse --stop-nonopt M= m= -- $words[2..] || continue
        string match --quiet -- '_autopair_*' $argv[2..] || continue
        bind --erase $argv_opts $argv[1]
    end
end

function _autopair_setup --on-variable fish_bind_mode
    set --local mode default
    test -n "$(bind --preset --mode insert)" && set mode insert
    bind --user --mode $mode | string match --quiet -- '*_autopair_*' && return
    _autopair_erase

    for key in '(' '[' '{' '"' "'" ')' ']' '}'
        bind --user --mode $mode $key &>/dev/null && continue
        bind --mode $mode $key \
            begin-undo-group self-insert '_autopair_command typed' end-undo-group
    end

    bind --preset --mode $mode | while read --tokenize --list words
        argparse --stop-nonopt preset M= -- $words[2..] || continue
        set --query argv[1] || continue
        set --local key $argv[1]
        set --local commands $argv[2..]
        bind --user --mode $mode $key &>/dev/null && continue
        switch "$commands"
            case 'complete*'
                bind --mode $mode $key '_autopair_command completing' $commands \
                    '_autopair_command completed'
            case '*delete*' '*kill*'
                bind --mode $mode $key \
                    begin-undo-group '_autopair_command deleting' $commands \
                    '_autopair_command deleted' end-undo-group
        end
    end
end

_autopair_setup

function _autopair_uninstall --on-event autopair_uninstall
    _autopair_erase
    functions --erase (functions --all | string match -- '_autopair_*')
    set --erase _autopair_grammar _autopair_previous
end
