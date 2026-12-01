# POS Reports and Google Sheets Pipeline

This project uses Selenium to download reports from a POS system, processes the data with Python and Google Sheets, and publishes output for Looker Studio.

## Jobs

| Script | Purpose |
| --- | --- |
| `hourly_action.py` | Refreshes daily sales and remaining-service data. |
| `daily_action.py` | Refreshes sales analysis and member-related data. |
| `monthly_action.py` | Refreshes the monthly package-balance report. |

The jobs need POS login credentials and a Google service-account key. The service account must be granted access to the spreadsheets used by the scripts.

## Deploy to OCI with Docker

These steps target Ubuntu 22.04 on OCI. The Docker image builds for the host architecture and supports both AMD64 and OCI Ampere ARM64 (`VM.Standard.A1.Flex`). Keep the instance running; scheduled jobs are not replayed after downtime.

### 1. Create the OCI instance

1. Create an Ubuntu 22.04 Compute instance. For Ampere, select `VM.Standard.A1.Flex`.
2. Assign a public IP, or configure another way to connect to the instance.
3. Allow inbound SSH (TCP port 22) only from your IP address. This application does not need an inbound application port.
4. Ensure the instance can make outbound HTTPS connections to GitHub, the POS site, Google APIs, and the package/browser download hosts.
5. If the POS system restricts source IP addresses, ask its administrator to allow the instance's outbound public IP.

### 2. Connect to Ubuntu

From Windows PowerShell, connect using your OCI private key and the instance's public IP:

```powershell
ssh -i "C:\path\to\oci-key.key" ubuntu@YOUR_INSTANCE_PUBLIC_IP
```

The remaining commands in this guide are run in the SSH session on the instance. Check its architecture with `uname -m`; OCI Ampere should report `aarch64`.

### 3. Install Docker Engine and Compose

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates curl
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
  -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu jammy stable" \
  | sudo tee /etc/apt/sources.list.d/docker.list > /dev/null

sudo apt-get update
sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
sudo systemctl enable --now docker
sudo docker run --rm hello-world
```

### 4. Clone the repository

```bash
cd ~
git clone https://github.com/animix-rw/bare-limited-public.git
cd bare-limited-public
```

### 5. Configure credentials

Create the environment file:

```bash
cp .env.example .env
nano .env
```

Set these values in `.env`:

| Variable | Value |
| --- | --- |
| `_URL` | POS login URL. |
| `_USERNAME` | POS username. |
| `_PASSWORD` | POS password. |
| `_GOOGLE_CRED` | Complete Google service-account JSON on one line. |

The example values are placeholders. If the Google key is in a JSON file, `jq -c . service-account.json` prints it as one line; paste that output as the value for `_GOOGLE_CRED`. Do not add the key file to this repository.

Restrict access to the environment file:

```bash
chmod 600 .env
```

`.env` is excluded from Git and from the Docker build context. Never commit or share its contents.

### 6. Build and start the scheduler

```bash
sudo docker compose up -d --build
sudo docker compose ps
sudo docker compose logs -f jobs
```

The first build downloads Python dependencies and Chromium. It may take several minutes. Press `Ctrl+C` to stop following logs; this does not stop the container.

### 7. Run a manual test

Before waiting for a scheduled run, test the hourly job manually:

```bash
sudo docker compose run --rm jobs python /app/hourly_action.py
```

This is a live run and updates Google Sheets. Confirm the expected sheets changed, then check scheduled output with:

```bash
sudo docker compose logs --tail=100 jobs
```

### 8. Prevent duplicate runs

After the OCI manual run succeeds, disable the `hourly`, `daily`, `monthly`, and `instant` workflows in the repository's **GitHub Actions** tab. The `instant` workflow runs the hourly job on pushes to `main`; leaving it enabled can cause duplicate updates.

## Schedule

All times are UTC. The container uses `Etc/UTC`.

| Job | Schedule |
| --- | --- |
| `hourly_action.py` | At minute 7 and 37 of every hour, every day. |
| `daily_action.py` | Daily at 18:00 UTC (02:00 the following day in Hong Kong). |
| `monthly_action.py` | At 14:00 UTC on the first of each month (22:00 Hong Kong time). |

The hourly cron expression runs all day, every day. If only Hong Kong business hours are intended, update `schedule.cron` before deployment. Jobs do not run immediately when the container starts; wait for the next scheduled time or use the manual test command above.

## Operations

View status and logs:

```bash
sudo docker compose ps
sudo docker compose logs -f jobs
```

Update the container after code changes:

```bash
cd ~/bare-limited-public
git pull --ff-only
sudo docker compose up -d --build
```

Stop the scheduler:

```bash
sudo docker compose down
```

The Compose service uses `restart: unless-stopped`; Docker is enabled at system startup. If the VM is powered off, cron does not catch up on missed runs after it starts again.

## Troubleshooting

- **`exec format error` during build:** Confirm the latest Dockerfile and Compose changes are deployed. Do not force `platform: linux/amd64` on an Ampere instance; `uname -m` should report `aarch64`.
- **Container exits because `.env` is missing:** Create `.env` from `.env.example` and fill in all four values.
- **Login or Google API errors:** Verify the POS credentials and URL. Confirm the Google service account has been shared on every spreadsheet the job accesses.
- **No job output yet:** The scheduler waits for the next cron time. Check `docker compose logs -f jobs` and confirm the VM is running.
- **Supercronic warns that it is not PID 1:** This is expected with Compose `init: true`; the init process handles child-process reaping.