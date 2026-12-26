# Optional Reminders and Weather experiments

These SwiftPM targets are isolated from the dock executable. Neither is a
packaged provider. No reminders or weather access occurs at host startup.

## Reminders (#47)

Only enable after a user action with at least one selected list. The signed
provider will need a Reminders purpose string (NSRemindersFullAccessUsageDescription)
and sandbox configuration. Do not send titles to diagnostics. Read incomplete
items in selected lists only. A completion rechecks the item and list, commits
one write and removes the row on success. A failure restores the underlying
item and preserves the visible row. Store changes refresh the selection.
Disable or observed revocation cancels the fetch and drops titles. Call refresh
on provider activation to detect permission changes that sent no notification.

Test real permission changes, cancellation, read-only lists and recurring
reminders in a disposable account before wiring completion into XPC.
Provide a confirmation UI for a specific item and expose write failures.

## Weather (#48)

| Service | Access and cost | Attribution |
| --- | --- | --- |
| [Open-Meteo](https://open-meteo.com/en/terms) | Free endpoint for qualifying non-commercial use under 10,000 calls/day, 5,000/hour and 600/minute. Commercial use requires a [paid plan](https://open-meteo.com/en/pricing). | Link to Open-Meteo, credit [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) and disclose transformations. |
| [WeatherKit](https://developer.apple.com/weatherkit/) | Apple Developer Program membership includes 500,000 calls/month. Higher tiers cost extra. | Show the Apple Weather mark and required legal attribution link. |

Use Open-Meteo for the non-commercial experiment. Review actual distribution
terms before enabling a public endpoint. Open-source licensing alone does
not establish eligibility. Never embed a paid API key in the app.

Choose London (UK), New York (US) or Tokyo (Japan) manually. Only fixed city
coordinates and forecast parameters go to the [forecast service](https://open-meteo.com/en/docs).
No device location or city search service is used. Display the returned local
date and Celsius high with credit, including in offline mode. Reuse a cached
response for an hour on enable. On refresh failure mark cached data stale
and discard results aged 24 hours or more. Disable cancels the request and
rejects late replies. The provider retains the last cached result per city
in its defaults. There is no background polling.

Before release, verify attribution in the actual panel and offline mode,
enforce request budgets across retries, and check signed network access.
