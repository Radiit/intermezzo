#!/bin/bash
# Local test runner for generate_facts.py
# Usage: ./scripts/test_generate.sh
# Requires: GITHUB_TOKEN, or a logged-in GitHub CLI (`gh auth login`)

set -e

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "=== Intermezzo Fact Generator — Local Test ==="
echo ""

# GitHub Models uses your GitHub token; fall back to the gh CLI's token.
if [ -z "$GITHUB_TOKEN" ]; then
    GITHUB_TOKEN="$(gh auth token 2>/dev/null || true)"
    export GITHUB_TOKEN
fi
if [ -z "$GITHUB_TOKEN" ]; then
    echo "ERROR: no GitHub token. Run 'gh auth login' or export GITHUB_TOKEN."
    exit 1
fi

# Check Python
if ! command -v python3 &>/dev/null; then
    echo "ERROR: python3 not found"
    exit 1
fi

# Install deps
echo "📦 Installing dependencies..."
pip install -q -r "$SCRIPT_DIR/requirements.txt"

# Backup current facts.json
FACTS_FILE="$REPO_ROOT/intermezzo/viewmodels/facts.json"
BACKUP="$FACTS_FILE.bak.$(date +%s)"
cp "$FACTS_FILE" "$BACKUP"
echo "💾 Backup: $BACKUP"

# Run generator
echo ""
echo "🚀 Running generator..."
cd "$REPO_ROOT"
python3 scripts/generate_facts.py

# Show diff
echo ""
echo "📊 Changes:"
echo "  Before: $(python3 -c "import json; d=json.load(open('$BACKUP')); print(f'v{d[\"version\"]}, {len(d[\"delivered\"])} facts')")"
echo "  After:  $(python3 -c "import json; d=json.load(open('$FACTS_FILE')); print(f'v{d[\"version\"]}, {len(d[\"delivered\"])} facts')")"

# Restore backup
echo ""
read -p "✅ Restore backup and discard test facts? [Y/n] " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Nn]$ ]]; then
    mv "$BACKUP" "$FACTS_FILE"
    echo "🔄 Restored original facts.json"
else
    echo "⚠️  Test facts kept in facts.json. Backup at $BACKUP"
fi
