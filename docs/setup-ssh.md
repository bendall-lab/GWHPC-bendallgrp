# SSH connection sharing (2FA once)

Pegasus asks for two-factor authentication on every new SSH connection. Every `ssh`, `scp`, `rsync` or editor connection is a new one, so it gets tedious. OpenSSH can authenticate **once**, keep that connection open in the background (the *master*), and let every later connection ride on it without prompting. This runs **on your own computer**, not on the cluster.

This is optional and is not part of the group's shared setup. Do the basic SSH key and 2FA setup first ([GW HPC onboarding guide](https://github.com/gwuniversity/hpc-onboarding)) and confirm a plain `ssh <username>@pegasus.arc.gwu.edu` works.

## 1. Add a host entry

Add this to `~/.ssh/config` on your local machine (create the file if needed):

```text
Host pegasus.cm
    HostName pegasus.arc.gwu.edu
    User <your-pegasus-username>
    ControlMaster auto
    ControlPath ~/.ssh/cm-%C
    ControlPersist 8h
    ServerAliveInterval 60
```

| Line | Meaning |
|---|---|
| `Host pegasus.cm` | A local nickname. Use it in place of the real hostname (`ssh pegasus.cm`). The name is arbitrary; `.cm` marks it as the connection-sharing entry. |
| `HostName`, `User` | The real server and your Pegasus username (not your handle; see [Usernames and handles](10-user-names.md)). |
| `ControlMaster auto` | If no master exists, the first connection becomes one; otherwise reuse the existing one. |
| `ControlPath ~/.ssh/cm-%C` | Where the master's control socket lives. `%C` is a short hash of host, port and user, which keeps the path under the OS socket-path length limit. |
| `ControlPersist 8h` | The master stays alive in the background for 8 hours after the last connection closes. Pick your own lifetime. |
| `ServerAliveInterval 60` | Sends a keepalive every 60 s so idle firewalls and NAT do not silently drop the master. |

With only this, the first `ssh pegasus.cm` prompts for 2FA and becomes the master; later `ssh pegasus.cm`, `scp`, `rsync -e ssh` and similar commands to `pegasus.cm` connect instantly.

## 2. Optional: a `gwhpc` shell function

The function starts the master explicitly if none is running, then connects. Put it in your local `~/.zshrc` (or `~/.bashrc`) and open a new terminal:

```bash
gwhpc () {
    local host="pegasus.cm"
    if ! ssh -O check "$host" 2> /dev/null
    then
        echo "No master found. Starting one (2FA required)..."
        ssh -fNM "$host" || return 1
    fi
    ssh "$host" "$@"
}
```

- `ssh -O check` asks whether a live master exists (it exits non-zero if not).
- `ssh -fNM` starts a master: `-M` master mode, `-N` run no command, `-f` go to the background after you authenticate. The 2FA prompt appears in the foreground first.
- `ssh "$host" "$@"` opens a shell, or runs a command if you gave one: `gwhpc` for a login shell, `gwhpc squeue --me` for one command.

The function is a convenience. It gives you a clean prompt-then-background start and a message when 2FA is needed; the config block alone does the actual sharing.

## 3. Use it

Everything that goes through the `pegasus.cm` name shares the master:

```bash
gwhpc                                   # interactive shell
scp results.tsv pegasus.cm:~/           # file copy
rsync -av data/ pegasus.cm:/scratch/bendallgrp/...   # (use your own paths)
```

Editors (VS Code Remote-SSH, etc.) can use `pegasus.cm` as the host name, so they connect without a second 2FA prompt while a master is alive.

Manage the master with `-O`:

```bash
ssh -O check pegasus.cm     # is a master running?
ssh -O exit pegasus.cm      # close it (you will need 2FA next time)
```

## Other moving parts

- **Your username.** Replace `<your-pegasus-username>` in the config. It is not committed anywhere in this repo.
- **Permissions.** `~/.ssh` should be mode `700` (`chmod 700 ~/.ssh`). The socket is the key to your session: anyone who can read it can open connections as you without 2FA. Do this only on a computer you own and lock; do not do it on a shared machine.
- **Windows.** The built-in Windows OpenSSH does not support `ControlMaster`. Use WSL (run everything inside the WSL shell) or skip this page.
- **The master does not survive everything.** Sleeping your laptop, switching networks or VPN, or a login-node reboot kills it. `ssh -O check` then fails and `gwhpc` starts a new one. If a plain `ssh pegasus.cm` ever hangs on a stale socket, run `ssh -O exit pegasus.cm` or delete the `~/.ssh/cm-*` file.
- **Which login node you land on.** `pegasus.arc.gwu.edu` fronts several login nodes (**VERIFY** whether it is round-robin). The master pins you to one node for as long as it lives, so a `tmux` session started in it is on that node. After a new master you may land on a different node; check with `hostname` before looking for your `tmux` session.
- **Off campus.** You may need the GW VPN to reach Pegasus (**VERIFY**). Connect it before starting the master.
- **Port forwarding** (Jupyter and similar) works through the master too: `ssh -L 8888:<node>:8888 pegasus.cm`.
- **Do not leave work only in the master's shell.** Long jobs belong in Slurm or `tmux` on the cluster ([SLURM and partitions](05-slurm-and-partitions.md)), not in a terminal that dies with the master.
