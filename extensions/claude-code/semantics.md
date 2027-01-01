# Foresay Claude Code Extension — Semantics

> Version: see `../../VERSION`. The Claude Code instance of `../../core/semantics.md`
> (formal semantics by citation).

## Host

Claude Code runs commands on the user's machine and calls services on the user's
behalf. It has no operation set of its own to cite; each act below is an operation of
git or of a code host, and its meaning is theirs. GitHub stands for the code host;
another one has equivalents.

## Acts ⟼ host operations

| Act | Host operation |
|-----|----------------|
| `push_branch`, `push_default_branch` | [`git push`](https://git-scm.com/docs/git-push) `<remote> <commit>:refs/heads/<branch>`, without `--force` |
| `delete_merged_branch` | `git push --delete <remote> <branch>` |
| `push_marker_tag` | `git push <remote> refs/tags/<tag>` |
| `merge_pull_request` | [Merge a pull request](https://docs.github.com/en/rest/pulls/pulls) |
| `create_issue`, `close_issue` | [Issues](https://docs.github.com/en/rest/issues/issues) |
| `create_comment` | [Issue comments](https://docs.github.com/en/rest/issues/comments) |
| `edit_own_text` | Update an issue, a pull request, or a comment (same three pages) |
| `set_label` | [Labels](https://docs.github.com/en/rest/issues/labels) |
| `publish_release` | [Releases](https://docs.github.com/en/rest/releases/releases), or `git push <remote> <tag>` |
| `upload_unlisted`, `upload_file` | the upload operation of the named service |
| `deploy` | the deploy operation of the named service |

## When an act is reversible

Core's RV1–RV3 (`../../core/protocol.yaml` `workflow.reversible`), applied to each act:

| Act | RV1, nothing delivered | RV3, verified undo |
|-----|------------------------|--------------------|
| `push_branch`, `push_default_branch`, `merge_pull_request` | passes only in a repository that nobody but the requester can read, when no workflow, deployment, or notification to others follows. In a public repository it is publishing | a revert commit leaves the original in the history: compensation, which the host must declare. |
| `delete_merged_branch` | as above | push the same commit again; the host has recorded its hash |
| `push_marker_tag` | as above; a tag can start a workflow, so look for one that listens to its name | delete the tag; the host has recorded its name and commit |
| `create_issue`, `create_comment`, `edit_own_text`, `close_issue`, `set_label` | as above; watchers of the repository are notified | an issue or comment can be deleted or edited back, if the host kept the old text |
| `upload_file` | passes when nobody else can open the file and nobody is notified | delete the upload |
| `upload_unlisted` | fails: whoever gets the link can open the file, and the host does not control where a link goes | — |
| `publish_release`, `deploy` | fails: others are told to use it | — |

Who can read a repository is a fact to look up before the act, not to assume from its
name. A list of collaborators is not enough: a public repository can have none. A
private repository in an organization has other readers.

What an act sets off belongs to the act. Before a push, a merge, a label, or a
comment, look for what listens to it: workflows, Pages, bots, and services outside
the repository that deploy from a branch.

## Pre/post-conditions the confirmation MUST surface

- **The target in full**: owner, repository, and branch or number.
- **What is sent**: for a push or a merge, the list of commits. New commits since the
  confirmation are scope that has grown.
- **Who can see it afterwards**: in the `Not reversible` line when RV1 fails, and with
  the parameters otherwise.

## Limits

A permission rule of Claude Code that allows a command without asking
([permissions](https://code.claude.com/docs/en/permissions)) is not evidence under
Foresay: it is a standing allow rule (core EN2). A standing grant is different in that
it names an act rather than a command, has conditions that are tested each time, and
leaves a record.
