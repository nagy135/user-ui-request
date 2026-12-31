# Delivery

Work on `master` and push it directly to `origin` (`git@github.com:nagy135/user-ui-request.git`). There is no relay, service, Nix build or activation. The repository is public, so keep hostnames, thread IDs and other private details out of it. SSH addresses are in the `fleet-work` skill.

Before committing, run `tests/check.sh` on the Mac. For interface changes also use the relevant steps in `tests/desktop.md`.

## Mac

The checkout is `/Users/Viktor/Code/user-ui-request`. `~/.agents/skills/user-ui-request` links to it, and the Claude and Codex skill paths resolve there too. Edits are therefore live before they are committed. `scripts/ask` compiles on first use after a source change and caches the binary by source hash in `~/Library/Caches/user-ui-request`.

After pushing, build and check the installed copy.

```sh
cd ~/.agents/skills/user-ui-request
git pull --ff-only origin master
scripts/ask --check < examples/notice.json
```

Expect `"status":"valid"`. Inside T3 Code the output also has the `thread` link.

## nixpi

The checkout is `/home/infiniter/services/user-ui-request`, reached as `infiniter`. It is only for working on the source, because the helper needs a macOS desktop. The skill is not installed there. Check that the working tree is clean, then update it.

```sh
git -C /home/infiniter/services/user-ui-request pull --ff-only origin master
```

## Verify

Compare `git rev-parse HEAD` in both checkouts with `git ls-remote origin refs/heads/master`. New skill instructions reach an agent when it next loads the skill.
