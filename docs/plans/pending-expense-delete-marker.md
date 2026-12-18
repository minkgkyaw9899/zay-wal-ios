# Pending expense deletion on the day screen

Status is approved by the owner. This follows iOS PR #5. Shared contract is `handoff/MOBILE_LEDGER_API_INTEGRATION.md` at `8b750c6`, including the `expense_delete` request type and `targetExpenseId`.

## Behavior

- Show a localized “Deletion requested” label on an expense while an open `expense_delete` request targets it. The label is readable by all members who can see the expense. Hide the Editor’s duplicate Ask to delete action while the request is open.
- Load the open Requests state when the day opens or is pulled to refresh. Reuse the shared membership model so a successful request reply updates the row immediately, even before a list reload. Replace the view’s session-only ID tracking with this state.
- On rejection, cancellation, or expiry, remove the marker once the refreshed request list confirms the outcome. After approval, refresh the ledger and day through their existing reload paths. The server decides whether a request is open and whether the expense is still visible.
- Preserve last-known markers if refreshing fails. If the server returns `request_exists`, reload Requests and show the current marker when the response includes the matching request. The Requests endpoint returns at most 200 rows, so the client cannot infer that an omitted expense has no pending request.

## Verification

Use a synthetic dev Space with an Editor and Owner. Verify immediate marking, persistence after navigating away and returning, discovery of another Editor’s request, marker removal after rejection or cancellation, and disappearance of the expense after approval. Check English and Burmese, Light and Dark, and largest Dynamic Type on iPhone 18 Pro Max. Put the implementation on a separate branch after plan approval.
