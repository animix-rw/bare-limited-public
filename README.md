Procedure:

1. Use Selenium to download reports from the POS system.
2. Process data in Python and Google Sheets.
3. Load processed data into Google Sheets for users to review or edit.
4. Connect the sheets to Looker Studio.

## Run the scheduled jobs with Docker

The Docker service runs all three jobs on UTC schedules and restarts automatically after a host reboot. It supports OCI AMD64 and Ampere ARM64 instances; Docker builds for the host's native architecture.

1. Install Docker Engine and the Docker Compose plugin on the OCI instance.
2. Clone this repository and enter its directory.
3. Copy `.env.example` to `.env`. Fill in `_URL`, `_USERNAME`, and `_PASSWORD`. Set `_GOOGLE_CRED` to the one-line JSON contents of the Google service-account key. Do not commit `.env`; it contains credentials.
4. Build and start the scheduler:

	```sh
	cp .env.example .env
	# Edit .env with the real credentials before starting.
	docker compose up -d --build
	```

5. View scheduler and job output with `docker compose logs -f jobs`.
6. To run a job immediately for a live test, use `docker compose run --rm jobs python /app/hourly_action.py`. It will update the connected Google Sheets.

The schedule matches the current GitHub Actions cron expressions: `hourly_action.py` at minutes 7 and 37 every hour, `daily_action.py` at 18:00 UTC, and `monthly_action.py` at 14:00 UTC on the first of each month. Once Docker runs have been verified, disable the GitHub workflows to avoid duplicate updates. `instant.yml` also runs the hourly job on pushes to `main`.