FROM debian:trixie-slim
ARG OMNIGRAPH_VERSION=v0.15.0
ARG OMNIGRAPH_SHA256=d7312ce49abca47a6bb47956b6987d32f650fa91678be1abd10e02824937bb15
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
