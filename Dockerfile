# Render-deployable Hermes Gateway.
# Inherits the upstream Dockerfile (which already handles s6-overlay,
# python+node deps, system packages, and the data volume). We add a
# tiny render-bootstrap layer that:
#   1. Writes platform tokens from env into the hermes config on first boot
#      (Render free tier has no persistent secrets in the filesystem; the
#      container reads them from env vars).
#   2. Sets CMD to `gateway run` so Render's web service stays attached.
#   3. Adds a port exposure (Render requires one even if we don't bind).
#
# Why not just CMD ["gateway","run"] on the upstream image?
#   - Upstream's CMD is empty (interactive by default). Render needs a long-
#     running foreground process for the web service to stay "live".
#   - Tokens + chat ids must be injected from env at runtime; the official
#     `hermes setup` expects interactive input which Render can't provide.

FROM ghcr.io/nousresearch/hermes-agent:latest

USER root

# Render blueprint reads this and routes to the gateway.
EXPOSE 8080

# Copy our bootstrap script that materializes config.yaml + .env from
# the env vars Render injects. Idempotent: safe to re-run on restart.
COPY render-bootstrap.sh /opt/hermes/docker/render-bootstrap.sh
RUN chmod +x /opt/hermes/docker/render-bootstrap.sh

# Run the bootstrap as a cont-init.d step so it executes once before the
# main-wrapper.sh sees the world.
RUN mkdir -p /etc/s6-overlay/s6-rc.d/cont-init.d && \
    cp /opt/hermes/docker/render-bootstrap.sh /etc/s6-overlay/s6-rc.d/cont-init.d/01-render-bootstrap.sh && \
    chmod +x /etc/s6-overlay/s6-rc.d/cont-init.d/01-render-bootstrap.sh

# Long-running foreground process: gateway. Render's health check will
# hit /healthz (if exposed) or just keep the container alive.
CMD ["gateway", "run"]

USER hermes
