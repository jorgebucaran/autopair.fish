source (status dirname)/../../conf.d/autopair.fish

function ready --on-event fish_prompt
    functions --erase ready
    echo >$temp/ready
end

function done
    commandline --insert '│'
    commandline >$temp/commandline
    exit
end

bind --mode default ctrl-x done
bind --mode insert ctrl-x done

if set --query key[1]
    bind $key $command
end
