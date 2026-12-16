# autopair.fish

> Close brackets and quotes as you type in the [Fish](https://fishshell.com) command line.

Type `(` and autopair.fish inserts `)` after the cursor. It does the same for `[`, `{`, `"` and `'`. Typing `)` in front of a `)` moves the cursor past it, and deleting the `(` of an empty pair deletes the `)` too.

## Installation

autopair.fish needs Fish 4.1 or newer. Install it with [Fisher](https://github.com/jorgebucaran/fisher):

```console
fisher install jorgebucaran/autopair.fish
```

## Using autopair.fish

### Closing pairs

When you type an opening bracket or quote, autopair.fish inserts the closing one after the cursor `│`. Typing `echo (` gives `echo (│)`, and typing `git commit --message='` gives `git commit --message='│'`. Ctrl-Z removes both characters at once.

autopair.fish never closes a pair:

- inside a string, where brackets are plain text. The exception is `$(` inside double quotes, which starts a command substitution: typing `echo "$(` gives `echo "$(│)"`.
- in a comment.
- after a backslash, as in `\(`.
- in front of a word, like `date` in `(│date`.
- in front of a closing bracket that has no opening bracket, like `)` in `(│ a)`.
- while Fish shows an autosuggestion that continues with the `(` you typed, so you can still accept the autosuggestion. With `ls (pwd)` in your history, typing `ls (` gives `ls (│`, and → gives `ls (pwd)│`.
- in text you paste.
- in the history search (Ctrl-R).

### Typing a closing character

If you type a closing character when the same character is after the cursor, autopair.fish moves the cursor past it instead of inserting another one. Typing `)` in `echo (date│)` gives `echo (date)│`.

### Deleting pairs

If you delete the opening character of an empty pair, autopair.fish deletes the closing character too. Backspace in `echo (│)` gives `echo │`, and Delete in `echo │()` gives `echo │`. This works with every key Fish uses to delete text, such as Ctrl-W and Alt-Backspace.

### Completing inside a pair

Tab and Shift-Tab complete inside a pair. Tab in `echo "$HO│"` gives `echo "$HOME/│"`, and Tab in `echo {/usr/lo│}` gives `echo {/usr/local/│}`. If there is nothing to complete, the line stays as it is. Ctrl-Z undoes the completion in one step.

## Key bindings

autopair.fish binds `(`, `)`, `[`, `]`, `{`, `}`, `"`, `'`, Tab, Shift-Tab and every key Fish uses to delete text. If you use Fish's Vi mode, autopair.fish works only in insert mode.

autopair.fish never replaces a key you bind yourself. Say you want Ctrl-W in `echo (│)` to give `echo │)`, like Fish's own Ctrl-W. Find the function Fish binds to Ctrl-W:

```console
$ bind --preset ctrl-w
bind --preset ctrl-w backward-kill-path-component
```

Then bind Ctrl-W to that function in your `~/.config/fish/config.fish`:

```fish
bind ctrl-w backward-kill-path-component
```

## License

[MIT](LICENSE.md)
