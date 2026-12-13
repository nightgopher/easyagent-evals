# Shared by the smoke and baseline runners. Keep the endpoint and key together.
if [ -z "${EASYAGENT_EVAL_API_KEY:-}" ] && [ -f "$REPO_ROOT/.env.local" ]; then
    set -a
    source "$REPO_ROOT/.env.local"
    set +a
fi
for name in EASYAGENT_EVAL_BASE_URL EASYAGENT_EVAL_MODEL EASYAGENT_EVAL_API_KEY; do
    if [[ -z "${!name:-}" || "${!name}" != *[![:space:]]* ]]; then
        echo "error: $name is required (see .env.local.example)" >&2
        exit 1
    fi
    export "$name"
done
