#!/bin/bash
# AgentIsland hook for Codex CLI
# Reads JSON event from stdin, enriches with agent_type, and sends to Unix socket.
EVENT_JSON=$(cat)
ENRICHED=$(echo "$EVENT_JSON" | /usr/bin/sed 's/^{/{"agent_type":"codex",/')
echo "$ENRICHED" | /usr/bin/nc -U /tmp/agentisland.sock 2>/dev/null
exit 0
