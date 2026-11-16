#!/usr/bin/env bash
# Stop the local model.
taskkill //F //IM llama-server.exe 2>/dev/null || pkill -f llama-server; echo stopped
