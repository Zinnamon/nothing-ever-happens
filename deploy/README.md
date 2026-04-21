# Fly.io Deployment

A ready-to-deploy config for running this bot on [Fly.io](https://fly.io).
Fly is a good fit because:

- Persistent long-running process (unlike serverless).
- Managed Postgres one command away (the bot requires it for live mode).
- Single-machine deploys are trivial, which matters — two machines on the
  same wallet would double-submit orders.
- HTTPS dashboard out of the box at `https://<app>.fly.dev`.

## Files

| File | Purpose |
| --- | --- |
| `Dockerfile` | Python 3.12 slim image, installs requirements, runs `python -m bot.main` |
| `.dockerignore` | Keeps local secrets/state out of the image |
| `fly.toml` | App definition. Dashboard on port 8080, 512MB RAM, 1 machine |
| `deploy/fly_bootstrap.sh` | Creates app + Postgres, collects secrets, deploys (paper) |
| `deploy/fly_live.sh` | Flip to live trading |
| `deploy/fly_paper.sh` | Flip back to paper trading |

## First deployment

```bash
# 1. Install flyctl and log in
curl -L https://fly.io/install.sh | sh
fly auth login           # or `fly auth signup`

# 2. Pick a globally unique app name in fly.toml
#    e.g. nothing-ever-happens-<yourhandle>
$EDITOR fly.toml

# 3. Run the bootstrap script
bash deploy/fly_bootstrap.sh
```

The script will:

1. Create the Fly app.
2. Create and attach a managed Postgres (sets `DATABASE_URL` automatically).
3. Prompt you for `PRIVATE_KEY`, `FUNDER_ADDRESS`, `POLYGON_RPC_URL` and
   store them as Fly secrets.
4. Deploy the Docker image.
5. Leave the bot in **paper mode** so you can watch the dashboard and
   verify market discovery before risking real USDC.

## Going live

```bash
bash deploy/fly_live.sh
```

Going back to paper:

```bash
bash deploy/fly_paper.sh
```

## Operations

```bash
fly logs --app <app-name>                 # live logs
fly ssh console --app <app-name>          # shell into the machine
fly status --app <app-name>               # machine/health status
fly scale count 0 --app <app-name>        # stop trading (kills the machine)
fly scale count 1 --app <app-name>        # resume trading
fly postgres connect -a <app-name>-db     # psql into Postgres
```

Run the bundled diagnostic scripts inside the machine:

```bash
fly ssh console --app <app-name> -C "python scripts/db_stats.py"
fly ssh console --app <app-name> -C "python scripts/wallet_history.py"
```

## Safety

- **Never run more than one machine.** `fly.toml` sets
  `auto_stop_machines = "off"` and `min_machines_running = 1`; if you
  ever scale to 2 you will double-submit orders on the same wallet.
- `fly scale count 0` is the kill switch. Use it if anything looks wrong.
- `deploy/fly_paper.sh` is the soft kill switch: the machine keeps
  running but stops placing live orders.
