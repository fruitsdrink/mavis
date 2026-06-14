# Dotfiles

Personal dotfiles + Mavis agent definitions.

## Layout

```
.
├── README.md
└── mavis-agents/
    ├── init-mavis-agents.sh        # one-shot installer
    ├── uninstall-mavis-agents.sh   # destructive: removes 6 agents
    └── agents/
        ├── frontend-expert/        # each: agent.md + config.yaml + description.txt + memory/
        ├── backend-expert/
        ├── qa-expert/
        ├── architect-expert/
        ├── security-expert/
        └── devops-expert/
```

## First-time setup (on a new machine)

1. Install [MiniMax Code](https://minimaxi.com/code) (it ships the `mavis` CLI + daemon).
2. Clone this repo:
   ```bash
   git clone https://github.com/<you>/dotfiles.git ~/dotfiles
   ```
3. Run the installer:
   ```bash
   cd ~/dotfiles/mavis-agents
   ./init-mavis-agents.sh
   ```

Done. The 6 global agents (frontend-expert, backend-expert, qa-expert, architect-expert, security-expert, devops-expert) are now wired into Mavis.

## Customize

Edit any `agents/<role>/agent.md` and re-run the installer. The script is **idempotent** — it overwrites in place, doesn't recreate.

## Push changes to all your machines

```bash
cd ~/dotfiles
git add mavis-agents
git commit -m "tune frontend-expert: focus more on accessibility"
git push
```

On every other machine:

```bash
cd ~/dotfiles && git pull
./mavis-agents/init-mavis-agents.sh
```

## Memory syncs too

Each `agents/<role>/memory/` is committed. When a Mavis agent learns something worth remembering, the entry lands in `~/.mavis/agents/<role>/memory/MEMORY.md`. Commit + push it to share with other machines.

## Project-level reins (Recalla, etc.)

Project-specific agent overrides live inside the project repo at `.harness/reins/`. They ride along with the project's git history — not part of this dotfiles repo. See `recalla/.harness/` for an example.
