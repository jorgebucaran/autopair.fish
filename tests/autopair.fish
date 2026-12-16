function press --description 'Press keys and print the command line with │ at the cursor'
    set --local done \x18
    set --local temp (command mktemp -d)
    set --local config (status dirname)/fixtures/config.fish
    set --local terminal \
        script /dev/null fish --no-config --init-command 'source $config'

    if test (command uname) = Linux
        set terminal script /dev/null --command \
            "fish --no-config --init-command 'source \$config'"
    end

    command mkfifo $temp/ready

    begin
        read <$temp/ready

        printf %s $argv[1]

        for keys in $argv[2..]
            command sleep 0.05
            printf %s $keys
        end

        printf %s $done
    end | TERM=dumb temp=$temp config=$config command $terminal >/dev/null

    string collect <$temp/commandline
    command rm -r $temp
end

set enter \r
set escape \e
set backspace \x7f
set delete \e\[3~
set left \e\[D
set right \e\[C
set tab \t
set shift_tab \e\[Z
set ctrl_r \x12
set ctrl_w \x17
set ctrl_z \x1a
set alt_enter \e\r
set alt_backspace \e\x7f

@test "( closes a pair" \
    (press 'echo (') = 'echo (│)'
@test "[ closes a pair" \
    (press 'echo $PATH[') = 'echo $PATH[│]'
@test "{ closes a pair" \
    (press 'echo {') = 'echo {│}'
@test "\" closes a pair" \
    (press 'echo "') = 'echo "│"'
@test "' closes a pair" \
    (press "git commit --message='") = "git commit --message='│'"
@test "ctrl-z removes both characters" \
    (press 'echo (' $ctrl_z) = 'echo │'
@test "closes a pair in front of a space" \
    (press 'echo  a' $left$left '(') = 'echo (│) a'
@test "closes a pair in front of a closing character" \
    (press 'echo ([') = 'echo ([│])'
@test "closes a pair on a new line" \
    "$(press 'begin' $alt_enter 'echo (')" = "\
begin
echo (│)"

@test "doesn't close a pair in front of a word" \
    (press 'echo date' $left$left$left$left '(') = 'echo (│date'
@test "doesn't close a pair in front of an unmatched closing bracket" \
    (press 'echo  a)' $left$left$left '(') = 'echo (│ a)'
@test "doesn't close a pair inside a string" \
    (press 'echo "a(') = 'echo "a(│"'
@test "closes \$( inside double quotes" \
    (press 'echo "$(') = 'echo "$(│)"'
@test "doesn't close a pair in a comment" \
    (press 'echo # see (') = 'echo # see (│'
@test "doesn't close a pair after a backslash" \
    (press 'echo \(') = 'echo \(│'
@test "doesn't close a pair while the autosuggestion continues" \
    (press 'ls (pwd)' $enter 'ls ' '(') = 'ls (│'
@test "accepts the autosuggestion after an opening character" \
    (press 'ls (pwd)' $enter 'ls ' '(' $right) = 'ls (pwd)│'
@test "doesn't close a pair in pasted text" \
    (press \e\[200~'echo ('\e\[201~) = 'echo (│'
@test "doesn't close a pair in the history search" \
    (press 'ls (pwd)' $enter $ctrl_r 's (' $enter) = 'ls (pwd)│'
@test "backspace deletes one character in the history search" \
    (press 'ls (pwd)' $enter $ctrl_r 's (x' $backspace $enter) = 'ls (pwd)│'

@test "moves past a closing parenthesis" \
    (press 'echo (date)') = 'echo (date)│'
@test "moves past a closing quote" \
    (press 'echo "hi"') = 'echo "hi"│'
@test "moves past a closing quote after an escaped quote" \
    (press "echo 'Let\\''") = "echo 'Let\\''│"
@test "types a closing bracket inside a string" \
    (press 'echo "a)') = 'echo "a)│"'

@test "backspace deletes an empty pair" \
    (press 'echo (' $backspace) = 'echo │'
@test "delete deletes an empty pair" \
    (press 'echo (' $left $delete) = 'echo │'
@test "ctrl-w deletes nested empty pairs" \
    (press 'echo foo([' $ctrl_w) = 'echo │'
switch $version
    case '4.0.*' '4.1.*' '4.2.*' '4.3.*' '4.4.*' '4.5.*' '4.6.*' '4.7.*' 4.8.0
        @test "alt-backspace deletes the inner empty pair" \
            (press 'echo foo([' $alt_backspace) = 'echo foo(│)'
    case '*'
        @test "alt-backspace deletes nested empty pairs" \
            (press 'echo foo([' $alt_backspace) = 'echo foo│'
end
@test "ctrl-z restores an empty pair" \
    (press 'echo (' $backspace $ctrl_z) = 'echo (│)'
@test "backspace keeps a quote that starts another string" \
    (press 'echo "abc"' '"def"' $left$left$left$left$left $backspace) \
    = 'echo "abc│"def"'

@test "tab completes a variable inside double quotes" \
    (press 'echo "$TMPDI' $tab) = 'echo "$TMPDIR/│"'
@test "shift-tab completes a variable inside double quotes" \
    (press 'echo "$TMPDI' $shift_tab) = 'echo "$TMPDIR/│"'
@test "tab finishes a variable inside double quotes" \
    (press 'echo "$versio' $tab) = 'echo "$version" │'
@test "tab completes a variable inside nested pairs" \
    (press 'echo (echo "$TMPDI' $tab) = 'echo (echo "$TMPDIR/│")'
@test "tab completes a word inside braces" \
    (press 'echo {/usr/lo' $tab) = 'echo {/usr/local/│}'
@test "shift-tab completes a word inside braces" \
    (press 'echo {/usr/lo' $shift_tab) = 'echo {/usr/local/│}'
@test "tab completes a word inside a block" \
    (press '{ cd /usr/lo' $tab) = '{ cd /usr/local/│}'
@test "tab leaves the line as it is when nothing completes" \
    (press 'echo {/nonexistent' $tab) = 'echo {/nonexistent│}'
@test "shift-tab leaves the line as it is when nothing completes" \
    (press 'echo {/nonexistent' $shift_tab) = 'echo {/nonexistent│}'
@test "ctrl-z undoes a completion" \
    (press 'echo "$TMPDI' $tab $ctrl_z) = 'echo "$TMPDI│"'

@test "vi insert mode closes a pair" \
    (press fish_vi_key_bindings $enter 'echo (') = 'echo (│)'
@test "vi normal mode keeps its keys" \
    (press fish_vi_key_bindings $enter $escape '(') = '│'
@test "switching back from vi closes pairs" \
    (press fish_vi_key_bindings $enter \
        fish_default_key_bindings $enter \
        'echo (') = 'echo (│)'
@test "keeps a key you bind yourself" \
    (key=ctrl-w command=backward-kill-path-component press 'echo (' $ctrl_w) \
    = 'echo │)'

@test "uninstall gives the keys back" \
    (press 'emit autopair_uninstall' $enter 'echo (') = 'echo (│'
@test "uninstall keeps the keys after switching key bindings" \
    (press 'emit autopair_uninstall' $enter \
        fish_vi_key_bindings $enter \
        'echo (') = 'echo (│'
