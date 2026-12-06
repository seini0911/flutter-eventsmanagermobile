# Self-hosted CI runner (fallback)

CI runs on GitHub-hosted runners by default. If those are unavailable (billing limits, account
restrictions, blocked minutes), run the same workflow on this PC:

1. Docker Desktop → Settings → Resources → WSL integration → enable **Ubuntu-24.04**.
2. In Ubuntu: `./infra/ci-runner/setup-runner.sh seini0911/flutter-eventsmanagermobile <token>`
   (token: `gh api -X POST repos/seini0911/flutter-eventsmanagermobile/actions/runners/registration-token --jq .token`).
3. GitHub → Settings → Secrets and variables → Actions → Variables: `CI_RUNS_ON` = `["self-hosted","linux","josent"]`.

Delete the variable to go back to GitHub-hosted runners. The runner is the official
`actions/runner` release, checksum-verified. The repository is public, so the workflow never sends
pull requests from forks to this runner: they always run on GitHub-hosted machines.
