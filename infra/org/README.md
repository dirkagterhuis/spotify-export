# Organization policies (B.1e, B.1g)

Service control policies (SCPs) for the AWS Organization. They are applied by hand from the management account (SCPs never apply to that account itself), and this folder is the reviewed source of truth: change the JSON here first, then paste it into the console.

## `guardrail-scp.json`

Attached to the member account `spotify-export` only. `FullAWSAccess` stays attached: every statement here is a `Deny`, so it works no matter what else is attached above the account.

| Statement | What it does |
| --- | --- |
| `DenyAllRegionsExceptFrankfurt` | Every call outside `eu-central-1` is denied, except for global services (IAM, STS, Budgets) and the few S3 calls that always go to `us-east-1`. |
| `DenyEveryServiceNotOnTheAllowList` | Every service not on the list is denied, EC2, SageMaker and Bedrock included, even for an admin. CloudTrail is read-only (the free event history). |
| `DenyLongLivedCredentials` | No IAM users, access keys or console passwords. People use Identity Center, CI uses OIDC. |
| `DenyLeavingTheOrganization` | A compromised admin can't take the account out of the organization to escape these rules. |

Adding a service later: change the allow-list here, get it reviewed, then update the policy in the console. A deploy that fails with `explicit deny in a service control policy` means the list is missing something.

The SCP size limit is 5,120 characters. The policy is about 900 characters minified, so there is plenty of room.

### Applying it

From the management account (root until B.1f, then your Identity Center user):

1. Organizations → Policies → Service control policies → Create policy. Name `spotify-export-guardrail`, paste the JSON, create.
2. Open the policy → Targets → Attach → the `spotify-export` account (not the root, not an OU).
3. Check: AWS accounts → `spotify-export` → Policies shows both `FullAWSAccess` and `spotify-export-guardrail`.

## Kill switch (B.1g)

When the member account's spend for the month reaches $11 (about €10), AWS Budgets attaches `deny-all-scp.json` to the `spotify-export` OU, which holds only the `spotify-export` account. From then on every API call in that account is refused, for every user and role, admins included. Nothing is deleted. Switching it back on is a deliberate step: detach the SCP by hand.

| File | What it is |
| --- | --- |
| `deny-all-scp.json` | The SCP itself, one `Deny` on `*`. Created as `spotify-export-deny-all` but **not attached** until the budget fires (or you test it). |
| `budgets-action-role-trust.json` | Who may use the role: only the Budgets service, and only for the `spotify-export-kill-switch` budget in the management account. The `aws:SourceAccount` / `aws:SourceArn` conditions stop another account's budget from borrowing it (the "confused deputy" problem). |
| `budgets-action-role-policy.json` | What the role may do: attach and detach that one SCP on that one OU. Nothing else, so even if the role were misused it couldn't touch other policies, OUs or accounts. |

The role lives in the management account because only that account can attach SCPs. The two role files hold placeholders: `<MANAGEMENT_ACCOUNT_ID>`, `<ORG_ID>` (`o-…`), `<DENY_ALL_SCP_ID>` (`p-…`) and `<SPOTIFY_EXPORT_OU_ID>` (`ou-…`). Fill them in when pasting into the console. The SCP's ARN contains the org and policy IDs; the OU ID is shown on the OU. The real values are kept outside git, in `ids.local.md` in this folder (gitignored).

Why an OU: a budget action can only target organizational units, not a single account. So `spotify-export` sits alone in its own OU `spotify-export`. Anything moved into that OU later gets frozen with it. The guardrail SCP stays attached to the account itself, and `FullAWSAccess` is attached to the OU (every level of the tree needs it, or everything below is denied).

What it doesn't stop: calls that don't come from a principal in the account, like anonymous requests to API Gateway (the throttle and 14f handle those). A Lambda behind API Gateway may still be invoked, but it can't reach DynamoDB or anything else, and Lambda's free tier covers far more than a few stray calls.

### Applying it

From the management account, signed in to the access portal with `AdministratorAccess`:

0. **OU.** Organizations → AWS accounts → Root → Actions → Create new organizational unit `spotify-export`, then move the `spotify-export` account into it.
1. **SCP.** Organizations → Policies → Service control policies → Create policy. Name `spotify-export-deny-all`, paste `deny-all-scp.json`, create. Do not attach it. Its ARN holds the organization ID (`o-…`) and the policy ID (`p-…`) that `budgets-action-role-policy.json` needs.
2. **Budget.** Billing → Budgets → Create budget → Customize → Cost budget. Name `spotify-export-kill-switch`, monthly, recurring, fixed $11, all services (no filters). Alerts: 80% actual and 100% actual, email. No forecasted alert: a wrong forecast must never lock the account.
3. **Role.** IAM → Roles → Create role → Custom trust policy, paste `budgets-action-role-trust.json`. Skip the managed policies, name it `spotify-export-budgets-action`, create. Then on the role: Add permissions → Create inline policy → JSON, paste `budgets-action-role-policy.json` (with the IDs filled in), name it `attach-deny-all-scp`.
4. **Action.** Budgets → select the budget → Actions → Edit → step *Attach actions* → Add action (an action hangs on an alert threshold; there is no separate Actions tab). Role `spotify-export-budgets-action`, action type *Apply a service control policy*, policy `spotify-export-deny-all`, target the `spotify-export` OU (never Root), on the 100% actual alert, **automatic** (no approval step), and an email for when it runs.

### Testing it

An action only fires once actual spend passes $11, so the two halves are tested apart:

1. **The SCP works.** Attach `spotify-export-deny-all` to the `spotify-export` OU by hand. In the CLI: `aws sts get-caller-identity --profile spotify-export-admin` still works (STS identity calls aren't blocked by SCPs), but `aws lambda list-functions --profile spotify-export-admin` must fail with `explicit deny in a service control policy`. Detach it, and the same call works again.
2. **The action is wired up.** Open the action and check: role, policy, target account, threshold 100%, automatic, status *Standby*. Budget emails have no test button; the `$1` budget from B.1c uses the same mechanism, so its alerts arriving is the check that email delivery works.

### After a real trigger

Find out why first (Cost Explorer, grouped by service, then by usage type). Fix the cause. Then undo it: on the budget's action, *Reverse action* (or Organizations → the `spotify-export` OU → Policies → detach `spotify-export-deny-all`). Spend is still above $11 for the rest of that month, so the action won't protect you again until the budget resets on the 1st. Watch the account closely in between.
