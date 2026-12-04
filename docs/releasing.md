# Publishing a release

## Codex workflows

Use `$per-hour-release` to prepare and publish a release end to end, including
validation, commit, push, PR creation, merge and upload workflow verification.
It runs both stages automatically without a separate publication request.
Use `$per-hour-prepare-release` to stop at the PR, or
`$per-hour-publish-release` to publish an already prepared PR.
Creating or editing these skills does not execute a release.

## Local checkout after the workflow

Complete each requested workflow with the invoking checkout on the updated
`main`: after the verified PR for standalone preparation, or after publication,
workflow completion and ZIP verification for publication and the combined workflow.
During the combined workflow, defer preparation's checkout step until publication
finishes. Keep the PR number, head branch and reviewed SHA before switching so
publication does not depend on the currently checked-out branch.

Fetch `main` from the selected remote and inspect local changes, the index and
worktrees. Fast-forward local `main` to the fetched remote commit and switch to
it; create the local tracking branch if it does not yet exist. When already on
`main`, use `git merge --ff-only <remote>/main`. If switching to a stale `main`
would collide with retained edits, first advance its idle local reference only
after confirming it is an ancestor of remote `main` and is not checked out in
another worktree, then switch. Never overwrite a divergent branch.
Preserve unrelated files and staging choices, carrying compatible edits through
the switch. Do not reset, clean, force checkout, stash work automatically, delete
branches or create a commit to finish this step. If local changes, a divergent
`main` or another worktree prevent completion, keep the work intact and report
the actual branch and blocker. Verify the final branch and HEAD against the
fetched remote `main` before reporting completion.

## One-time setup

1. Generate a token in [CurseForge API Tokens](https://www.curseforge.com/account/api-tokens)
   using the account that manages project **486717** (Per Hour).
2. Open the repository's [Actions secrets](https://github.com/eavidaze/wow-addon-per-hour/settings/secrets/actions),
   choose **New repository secret**, name it **CF_API_KEY**, and paste the token as its value.

## Prepare a version

1. Review the changes since the previous published Forever release. Update
   `## Version` in `per-hour.toc` if a new version has not already been prepared.
   Keep `## Interface` unchanged unless the target client changes.
2. Update the usage instructions in `README.md`, the text in
   [curseforge-listing.md](curseforge-listing.md), and the release notes in
   `docs/releases/<version>.md` to match the new behavior.
3. Run `lua tests/forever.lua` with Lua 5.1 and generate the local package with
   `.\scripts\package.ps1`. Check the ZIP version, folder layout and load references.
   Validate the addon in game; simulation results alone do not establish gameplay compatibility.
4. Review and commit the prepared changes, then merge the release branch into `main`.
   Merge only the version and behavior intended for this release.

## Publish

1. Confirm that `main` contains the prepared version and reviewed release notes.
   The prepared version is `2.3.1-forever`; its notes are in
   [releases/2.3.1-forever.md](releases/2.3.1-forever.md).
2. On [New release](https://github.com/eavidaze/wow-addon-per-hour/releases/new),
   create a tag using `v` plus the base version, without `-forever`
   (`v2.3.1` for this version),
   select `main` as the target, copy the user-facing release notes, and click **Publish release**.
3. Follow **Release Addon** in [Actions](https://github.com/eavidaze/wow-addon-per-hour/actions).
   It runs the Lua checks, packages the addon, uploads it to CurseForge,
   and attaches the ZIP to the GitHub release.

The workflow's `-g forever` option adds `-forever` to the package filename and
upload label when absent. The GitHub release title and tag stay `v2.3.1`;
the source TOC and release-notes filename retain `2.3.1-forever`.

Only a published GitHub Release triggers this workflow; a normal commit, branch
push, draft release or tag push alone does not publish the addon. CurseForge may
need to process or approve the uploaded file before making it available.

The GitHub token is provided automatically. Only `CF_API_KEY` needs manual setup.
Use this workflow as the publishing path; if an older CurseForge packaging webhook
is active, disable it before publishing to avoid duplicate uploads.

The project name, summary and description live in [curseforge-listing.md](curseforge-listing.md).
Copy each section into the corresponding CurseForge field when updating the listing;
the release workflow does not synchronize these fields.

Reference: [WoW Packager](https://github.com/BigWigsMods/packager).
