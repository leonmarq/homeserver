FROM debian:trixie-slim
ARG OMNIGRAPH_VERSION=edge-20261110-b125d97
ARG OMNIGRAPH_SHA256=d5b3a50aaec2ea9784b7a75ebea8510d308a430710429f0d95cdd1e0fca94c3a
RUN apt-get update && apt-get install -y --no-install-recommends ca-certificates curl libgcc-s1 \
    && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL "https://github.com/ModernRelay/omnigraph/releases/download/${OMNIGRAPH_VERSION}/omnigraph-linux-x86_64.tar.gz" -o /tmp/omnigraph.tar.gz \
    && printf '%s  /tmp/omnigraph.tar.gz\n' "$OMNIGRAPH_SHA256" | sha256sum --check \
    && tar -xzf /tmp/omnigraph.tar.gz -C /usr/local/bin omnigraph omnigraph-server \
    && rm /tmp/omnigraph.tar.gz \
    && omnigraph version
USER 1000:1000
ENV HOME=/tmp
ENTRYPOINT ["omnigraph-server"]
CMD ["--cluster", "file:///data", "--bind", "0.0.0.0:8080", "--require-all-graphs", "--mcp-allowed-host", "dyn.aiomvp.com"]
