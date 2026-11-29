// Financial history stays stored, but is not displayed while finance is disabled.
export function isFinancialNotification(notification: {
  notification_type: string;
  reference_type: string | null;
}): boolean {
  return [notification.notification_type, notification.reference_type ?? ""].some(
    (value) => /(?:^|_)(?:payment|subscription|settlement)(?:_|$)/.test(value)
  );
}
