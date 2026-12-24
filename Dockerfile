FROM python:3.11-slim-bookworm

LABEL maintainer="Agent Eval Labs"
LABEL org.opencontainers.image.title="Agent Security & Eval Gate"
LABEL org.opencontainers.image.description="Zero-egress local CI/CD safety harness for autonomous AI agents (OWASP LLM Top 10 2026)"
LABEL org.opencontainers.image.licenses="MIT"

ENV PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1 \
    DEBIAN_FRONTEND=noninteractive

WORKDIR /app

# Install only curl + ca-certificates (entrypoint uses Python stdlib only).
# Remove unused pip/wheel/setuptools/jaraco packages to minimize attack surface & CVEs.
RUN apt-get update && \
    apt-get install -y --no-install-recommends curl ca-certificates && \
    rm -rf /var/lib/apt/lists/* && \
    rm -rf /usr/local/lib/python*/site-packages/wheel* \
           /usr/local/lib/python*/site-packages/jaraco* \
           /usr/local/lib/python*/site-packages/setuptools* \
           /usr/local/lib/python*/site-packages/pip* \
           /usr/local/bin/pip*

COPY packs/sample_25/ /app/packs/sample_25/
COPY entrypoint.sh /app/entrypoint.sh

RUN chmod +x /app/entrypoint.sh

ENTRYPOINT ["/app/entrypoint.sh"]
