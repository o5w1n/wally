/** Ghana keeps UTC+0 all year, so Accra time is UTC time. */
export const accraHour = (at = new Date()) => at.getUTCHours();

/** The app turns Wally sleepy from 18:00. Here he sleeps until 05:00. */
export const isWallySleepy = (hour: number) => hour >= 18 || hour < 5;

export function accraTime(at = new Date()): string {
  return at.toISOString().slice(11, 16);
}
