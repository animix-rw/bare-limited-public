FROM python:3.10-slim-bookworm

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    TZ=Etc/UTC \
    CHROME_PATH=/opt/chrome/chrome-linux64/chrome \
    CHROMEDRIVER_PATH=/opt/chromedriver/chromedriver-linux64/chromedriver

ARG SUPERCRONIC_VERSION=v0.2.33

RUN apt-get update && apt-get install -y --no-install-recommends \
    ca-certificates \
    curl \
    fonts-liberation \
    jq \
    libasound2 \
    libatk-bridge2.0-0 \
    libatk1.0-0 \
    libatspi2.0-0 \
    libcairo2 \
    libcups2 \
    libdbus-1-3 \
    libdrm2 \
    libfontconfig1 \
    libgbm1 \
    libglib2.0-0 \
    libgtk-3-0 \
    libnspr4 \
    libnss3 \
    libpango-1.0-0 \
    libx11-6 \
    libx11-xcb1 \
    libxcb1 \
    libxcomposite1 \
    libxdamage1 \
    libxext6 \
    libxfixes3 \
    libxkbcommon0 \
    libxrandr2 \
    libxrender1 \
    libxshmfence1 \
    libxss1 \
    libxtst6 \
    unzip \
    util-linux \
    && rm -rf /var/lib/apt/lists/*

RUN set -eu; \
    curl -fsSL https://googlechromelabs.github.io/chrome-for-testing/last-known-good-versions-with-downloads.json -o /tmp/chrome.json; \
    CHROME_URL="$(jq -r '.channels.Stable.downloads.chrome[] | select(.platform == "linux64") | .url' /tmp/chrome.json)"; \
    DRIVER_URL="$(jq -r '.channels.Stable.downloads.chromedriver[] | select(.platform == "linux64") | .url' /tmp/chrome.json)"; \
    mkdir -p /opt/chrome /opt/chromedriver /app/excel; \
    curl -fsSL "$CHROME_URL" -o /tmp/chrome.zip; \
    curl -fsSL "$DRIVER_URL" -o /tmp/chromedriver.zip; \
    unzip -q /tmp/chrome.zip -d /opt/chrome; \
    unzip -q /tmp/chromedriver.zip -d /opt/chromedriver; \
    chmod +x /opt/chrome/chrome-linux64/chrome /opt/chromedriver/chromedriver-linux64/chromedriver; \
    rm /tmp/chrome.json /tmp/chrome.zip /tmp/chromedriver.zip

RUN curl -fsSL "https://github.com/aptible/supercronic/releases/download/${SUPERCRONIC_VERSION}/supercronic-linux-amd64" \
    -o /usr/local/bin/supercronic \
    && chmod +x /usr/local/bin/supercronic

WORKDIR /app

COPY requirements.txt ./
RUN pip install --no-cache-dir -r requirements.txt

COPY _source.py daily_action.py hourly_action.py monthly_action.py schedule.cron ./

CMD ["/usr/local/bin/supercronic", "/app/schedule.cron"]