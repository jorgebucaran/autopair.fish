status is-interactive || exit
commandline --input= &>/dev/null || exit

function _autopair_closers --argument-names text
    set --local token (commandline --input="$text"x --current-token |
        string replace --all --regex -- '\\\\.' _ |
        string replace --all --regex -- "'[^']*'|\"[^\"]*\"" '')

    string match --quiet -- '*x' "$token" || return
    string match --regex -- "['\"]" $token || printf '%s\n' ')' ']' '}'
end

function _autopair_pair --argument-names before key
    set --local closers ')' ']' '}' '"' "'"
    set --local close $closers[(contains --index -- $key '(' '[' '{' '"' "'")]

    test -n "$(_autopair_closers "$before")" &&
        contains -- "$close" (_autopair_closers "$before$key") && echo $close
end

function _autopair_close
    commandline --search-field >/dev/null && return
    commandline --showing-suggestion && return

    set --local buffer "$(commandline)"
    set --local cursor (commandline --cursor)
    set --local before (string sub --length (math $cursor - 1) -- "$buffer")
    set --local key (string sub --start $cursor --length 1 -- "$buffer")
    set --local next (string sub --start (math $cursor + 1) --length 1 -- "$buffer")
    set --local closers (_autopair_closers "$before")

    if test "$next" = "$key" && contains -- $key $closers
        commandline --function delete-char
    else if contains -- "$next" '' ' ' \n $closers &&
            set --local close (_autopair_pair "$before" $key)
        commandline --insert -- $close
        commandline --function backward-char
    end
end

function _autopair_tab
    set --local buffer "$(commandline)"
    set --local cursor (commandline --cursor)
    set --local token (commandline --current-token --cut-at-cursor)
    set --local next (string sub --start (math $cursor + 1) --length 1 -- "$buffer")

    if ! commandline --paging-mode &&
            string match --quiet --regex -- '\{[^}]*}\z|\$\w*"\z' "$token$next"
        commandline --function delete-char
    end
end

function _autopair_save
    set --global _autopair_buffer "$(commandline)"
end

function _autopair_delete
    set --local buffer $_autopair_buffer
    set --erase _autopair_buffer
    commandline --search-field >/dev/null && return

    set --local cursor (commandline --cursor)
    set --local after (string sub --start (math $cursor + 1) -- "$(commandline)")
    set --local length (string length -- "$buffer" "$after")
    set --local before (string sub --length (math $length[1] - $length[2]) -- "$buffer")

    while test (string length -- "$before") -gt $cursor
        set --local prev (string sub --start -1 -- "$before")
        set --local next (string sub --length 1 -- "$after")
        set before (string sub --end -1 -- "$before")
        set after (string sub --start 2 -- "$after")

        contains -- "$next" (_autopair_pair "$before" $prev) || break
        commandline --function delete-char
    end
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
        bind --mode $mode $key begin-undo-group self-insert _autopair_close end-undo-group
    end

    bind --preset --mode $mode | while read --tokenize --list words
        argparse --stop-nonopt preset M= -- $words[2..] || continue

        set --query argv[1] || continue
        set --local key $argv[1]
        set --local commands $argv[2..]

        bind --user --mode $mode $key &>/dev/null && continue

        switch "$commands"
            case 'complete*'
                bind --mode $mode $key _autopair_tab $commands
            case '*delete*' '*kill*'
                bind --mode $mode $key begin-undo-group _autopair_save $commands \
                    _autopair_delete end-undo-group
        end
    end
end

_autopair_setup

function _autopair_uninstall --on-event autopair_uninstall
    _autopair_erase
    functions --erase (functions --all | string match -- '_autopair_*')
end
