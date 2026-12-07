# Self-hosted CI runner (fallback)

CI runs on GitHub-hosted runners by default. When those are unavailable (for example the
account is locked for billing), the same workflow runs on this PC.

## Option A: Docker container (recommended on Windows with Docker Desktop)

1. Get a registration token (valid 1 hour):
   `gh api -X POST repos/seini0911/flutter-eventsmanagermobile/actions/runners/registration-token --jq .token`
   (or GitHub → Settings → Actions → Runners → New self-hosted runner).
2. From the repository root:
   `RUNNER_TOKEN=<token> docker compose -f infra/ci-runner/compose.yaml up -d --build`
   The registration is kept in a volume: later restarts need no token, and the runner restarts
   with Docker Desktop.
3. GitHub → Settings → Secrets and variables → Actions → Variables:
   `CI_RUNS_ON` = `["self-hosted","linux","josent"]`.

Logs: `docker compose -f infra/ci-runner/compose.yaml logs -f`.
Remove: `docker compose -f infra/ci-runner/compose.yaml down -v`, then delete the runner on GitHub.

## Option B: native runner in WSL2 Ubuntu or on a Linux machine

Needs Docker available in that system (Docker Desktop → Settings → Resources → WSL integration).
`./infra/ci-runner/setup-runner.sh seini0911/flutter-eventsmanagermobile <token>`, then step 3 above.

## Safety

- The runner is the official `actions/runner` release (pinned image, or checksum-verified archive).
- The repository is public: the workflow never sends pull requests from forks to this runner,
  they always use GitHub-hosted machines.
- CI uses its own ports and compose project (`josent-ci`), so it never touches the local
  `josent` stack or other stacks on this machine.
- Delete the `CI_RUNS_ON` variable to go back to GitHub-hosted runners.
