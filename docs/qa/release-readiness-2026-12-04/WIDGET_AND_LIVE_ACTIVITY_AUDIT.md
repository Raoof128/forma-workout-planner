# Widget and Live Activity audit

FORMA uses separate WidgetKit extension targets. The Training widget renders a
minimum App Group snapshot with Complete file protection. Owner epochs protect
deep links and account-specific buttons. The workout extension renders only
ActivityKit content and needs no App Group, account session or training DB.

Verify scene coverage on device: supported Home and Lock Screen widget sizes,
sign-out, account switch, revocation, lock state, Dynamic Island, StandBy,
and orphan/end recovery. System refresh and cached rendering are Apple-managed.
Track ActivityKit Complete and Skip against the rendered saved workspace so a
stale action cannot mark a shifted set or skip a newer rest. See
[findings](FINDINGS_REGISTER.md).
[WidgetKit](https://developer.apple.com/documentation/widgetkit/) ·
[ActivityKit](https://developer.apple.com/documentation/activitykit/)
